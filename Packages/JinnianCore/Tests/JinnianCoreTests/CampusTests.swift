import XCTest
import Foundation
@testable import JinnianCore

final class CampusTests: XCTestCase {
    let monday = Date(timeIntervalSince1970: 1609718400) // 2021-01-04 UTC

    func testWeekAndMissingDay() throws {
        let item: Value = ["courseName":"设计","startTime":"8:00","endTime":"09:35:00"]
        let explicit: Value = ["courseName":"开发","startTime":"12:00","endTime":"14:00","skrq":"2021-01-04 08:00:00"]
        let outside: Value = ["courseName":"下周","startTime":"08:00","endTime":"09:00","courseDate":"2021-01-11"]
        let rows = try Lesson.week(["data":[["itemList":[explicit,item]],.null,["itemList":[item,outside]]]],monday:monday)
        XCTAssertEqual(rows.map(\.day),["2021-01-04","2021-01-04","2021-01-06"])
        XCTAssertEqual(rows.map(\.start),["08:00","12:00","08:00"])
        XCTAssertTrue(try Lesson.week([],monday:monday).isEmpty)
    }
    func testMalformedIsNotEmpty() {
        for bad: Value in [.null,["itemList":"?"],["itemList":[["courseName":"课","startTime":"26:00","endTime":"01:00"]]]] {
            let payload: Value = bad == .null ? .null : [bad]
            XCTAssertThrowsError(try Lesson.week(payload,monday:monday))
        }
        XCTAssertFalse(CampusTime.validDay("2025-02-29"))
        XCTAssertTrue(CampusTime.validDay("2024-02-29"))
    }
    func testSchoolCalendar() {
        let calendar: Value = [["startDate":"2021-01-04","endDate":"2021-01-10","zc":"17"]]
        XCTAssertEqual(Lesson.label(calendar,monday:monday),"17")
        XCTAssertNil(Lesson.label(calendar,monday:monday.addingTimeInterval(604800)))
    }
    func testScores() throws {
        for (value, expected) in [(Value.number(0),"0分"),(.number(88.5),"88.5分"),("合格","合格"),(.null,"—")] {
            XCTAssertEqual(try Grade(["courseName":"A","cj":value]).result,expected)
        }
        XCTAssertThrowsError(try Grade(["cj":"90"]))
    }
    func testLoginBranches() throws {
        XCTAssertEqual(try LoginResult(["token":["token":"demo"]]),.session("demo"))
        XCTAssertEqual(try LoginResult(["uuid":"u","mobile":"x"]),.sms(phone:"x",challenge:"u"))
        XCTAssertEqual(try LoginResult(["isSimplePwd":.flag(true)]),.changePassword)
        XCTAssertThrowsError(try LoginResult(["token":"bad"]))
        XCTAssertThrowsError(try LoginResult(["mobile":"x"]))
        XCTAssertEqual(LoginResult.passwordBytes("中a"),Data("中a".utf8))
        XCTAssertEqual(LoginResult.passwordBytes("😀"),Data([237,160,189,237,184,128]))
    }
    func testEnvelope() throws {
        func read(_ raw: String) throws -> Value { try .response(Data(raw.utf8),status:200) }
        XCTAssertEqual(try read(#"{"code":1,"data":{"id":987654321012345678}}"#).field("id"),"987654321012345678")
        XCTAssertEqual(try read(#"{"code":1,"data":null}"#),.null)
        XCTAssertThrowsError(try read(#"{"code":true}"#))
        XCTAssertThrowsError(try read(#"{"code":401}"#)) { XCTAssertEqual($0 as? CampusError,.expired) }
        XCTAssertThrowsError(try read(#"{"code":0}"#)) { XCTAssertEqual($0 as? CampusError,.refused) }
        XCTAssertThrowsError(try Value.response(Data(),status:401))
    }
    func testRouting() throws {
        for e in Endpoint.allCases where e != .login && e != .sms {
            XCTAssertThrowsError(try e.request(token:nil))
            let r = try e.request(token:"sample",image:Data([1]))
            XCTAssertEqual(r.url?.host,"xuegong.jhc.cn")
            XCTAssertEqual(r.url?.scheme,"https")
            XCTAssertEqual(r.value(forHTTPHeaderField:"Authorization"),"sample")
            XCTAssertFalse(r.url!.absoluteString.contains("sample"))
            if e.changesRecords { XCTAssertNotEqual(e.method,"GET") }
        }
        let req = try Endpoint.scores.request(token:"test",fields:["xn":"A+B & C"])
        XCTAssertTrue(req.url!.absoluteString.contains("A%2BB%20%26%20C"))
        XCTAssertNil(try Endpoint.login.request(token:"wrong").value(forHTTPHeaderField:"Authorization"))
        XCTAssertThrowsError(try Endpoint.upload.request(token:"demo"))
    }
    func testWebHosts() {
        XCTAssertNotNil(SchoolWeb.address("https://xuegong.jhc.cn/page"))
        for invalid in ["http://jhc.cn","https://jhc.cn.evil.invalid","https://jhc.cn@abc.jhc.cn","https://a.jhc.cn/?token=x","file:///foo"] {
            XCTAssertNil(SchoolWeb.address(invalid))
        }
    }
    func testLeave() throws {
        var leave = Leave()
        XCTAssertNotNil(leave.issue(hasAttachment:true))
        leave.destination = "金华"; leave.remark = "测试"; leave.dorm = "否"; leave.reason = "有课（病假）"
        XCTAssertNotNil(leave.issue(hasAttachment:false))
        XCTAssertNil(leave.issue(hasAttachment:true))
        let r = try Endpoint.apply.request(token:"demo",body:leave.body(files:["proof.jpg"]))
        let sent = try JSONDecoder().decode(Value.self,from:XCTUnwrap(r.httpBody))
        XCTAssertEqual(sent["flowTaskId"],.number(1))
        XCTAssertEqual(sent["params"]["files"],["proof.jpg"])
        leave.end = leave.start.addingTimeInterval(-5)
        XCTAssertNotNil(leave.issue(hasAttachment:true))
    }
    func testPreviewIsolation() async throws {
        let a = PreviewCampus(), b = PreviewCampus()
        _ = try await a.response(.join,fields:["id":"a"])
        let rows = try await a.response(.mine), other = try await b.response(.mine)
        XCTAssertEqual(rows.array?.count,1)
        XCTAssertEqual(other.array?.count,0)
        _ = try await a.response(.reserve,fields:["seatId":"A1"])
        let seats = try await a.response(.library)
        XCTAssertEqual(seats.array?.first?.field("position"),"A1")
        _ = try await a.response(.apply,body:Leave().body(files:[]))
        let tasks = try await a.response(.submitted)
        XCTAssertEqual(tasks.array?.count,2)
        do { _ = try await a.response(.payment); XCTFail() } catch { XCTAssertEqual(error as? CampusError,.refused) }
    }
}
