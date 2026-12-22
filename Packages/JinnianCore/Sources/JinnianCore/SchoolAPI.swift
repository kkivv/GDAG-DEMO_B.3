import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum Endpoint: String, CaseIterable, Sendable {
    case login = "/cloud/permission/password-gesture/loginByTysfrz"
    case sms = "/cloud/permission/password-gesture/loginByTysfrz/sendSms"
    case match = "/cloud/permission/password-gesture/isMatchClient"
    case valid = "/cloud/permission/password-gesture/validOldToken"
    case renewConfig = "/cloud/permission/app-config-user/byKey"
    case renew = "/cloud/permission/password-gesture/login"
    case renewTicket = "/cloud/permission/password-gesture/getIpTokenByGesture"
    case signCourse = "/cloud/course/course-attendance/studentSign"
    case scanIn = "/cloud/activity/activity-user/scanSignUp"
    case scanOut = "/cloud/activity/activity-user/scanSignOut"
    case withdrawLeave = "/cloud/task/task-flow-approve/delMine"
    case logout = "/cloud/permission/per-teacher/logout"
    case profile = "/cloud/permission/wx/mineInfo"
    case menu = "/cloud/outservice/out-service/mine"
    case sst = "/cloud/outservice/out-service/sst"
    case week = "/cloud/course/course-class/mine"
    case calendar = "/cloud/course/academic-zc/zc"
    case terms = "/cloud/course/academic-term/all"
    case scores = "/cloud/course/course-score/student"
    case attendance = "/cloud/course/course-history/student"
    case agenda = "/cloud/message/message-custom/byMonth"
    case addAgenda = "/cloud/message/message-custom"
    case notices = "/cloud/message/message-notify/homeMessage"
    case channels = "/cloud/message/message-app/mobile"
    case inbox = "/cloud/message/message-notify/mobileByAppId"
    case read = "/cloud/message/message-notify/readByAppId"
    case events = "/cloud/activity/activity"
    case mine = "/cloud/activity/activity/mine"
    case event = "/cloud/activity/activity/details"
    case join = "/cloud/activity/activity-user/register"
    case cancelJoin = "/cloud/activity/activity-user/cancelSign"
    case clubs = "/cloud/activity/activity-organization/mobile"
    case club = "/cloud/activity/activity-organization/joinDetails"
    case points = "/cloud/activity/activity-grades/home/mine"
    case second = "/cloud/activity/activity-second-reward/mine"
    case honors = "/cloud/reward/reward/mine"
    case assessment = "/cloud/reward/reward-synthesis-grades/mine"
    case sport = "/cloud/sunsport/sun-sport-record/mine"
    case exitSchool = "/cloud/reward/reward-leave-school/mine"
    case survey = "/cloud/task/fm-user-todo-form/mineSurvey"
    case submitted = "/cloud/task/task-flow-approve/mineSubmit"
    case pending = "/cloud/task/task-flow-approve/mineApprove"
    case detail = "/cloud/task/task-flow-approve/details"
    case apply = "/cloud/task/task-flow"
    case finishLeave = "/cloud/task/task-apply-leave/removeApply"
    case upload = "/cloud/basic/sys-file-log/upload"
    case addresses = "/cloud/task/pair-address/all"
    case dorm = "/cloud/dorm/dorm-night/accessHistory"
    case stay = "/cloud/dorm/dorm-student-besides-details/mine"
    case library = "/cloud/reserve/reserve-lib-order/history"
    case branches = "/cloud/reserve/reserve-lib-zone/allTypeList"
    case dates = "/cloud/reserve/reserve-lib-config/canReserveDateRange"
    case zones = "/cloud/reserve/reserve-lib-zone/all"
    case desks = "/cloud/reserve/reserve-lib-seat/reserveByZoneId"
    case reserve = "/cloud/reserve/reserve-lib-order"
    case releaseSeat = "/cloud/reserve/reserve-lib-order/cancel"
    case wallet = "/dc/mobile/pay-order/ye"
    case payment = "/dc/mobile/pay-order/qrCode"
    case history = "/dc/mobile/pay-order/jyList"
    case coupons = "/cloud/ykt/ykt-consumption-coupons-details/mineCoupons"
    case electric = "/dc/mobile/electricity/history"
    case flats = "/dc/mobile/kd-room/flat"
    case buildings = "/dc/mobile/kd-room/building"
    case floors = "/dc/mobile/kd-room/floor"
    case rooms = "/dc/mobile/kd-room/room"
    case power = "/dc/mobile/kd-room/rest"
    case dining = "/dc/mobile/department/all"
    case foods = "/dc/mobile/foods/all"
    case donation = "/cloud/reward/reward-donated/mine"
    case drive = "/cloud/disk/disk/mine"

    public var method: String {
        switch self {
        case .renew, .renewTicket, .signCourse, .scanIn, .scanOut: return "POST"
        case .login, .sms, .logout, .week, .addAgenda, .read, .join, .apply, .finishLeave, .upload, .desks, .reserve, .releaseSeat: return "POST"
        case .cancelJoin, .withdrawLeave: return "DELETE"
        default: return "GET"
        }
    }
    public var changesRecords: Bool {
        switch self {
        case .signCourse, .scanIn, .scanOut, .withdrawLeave: return true
        case .addAgenda, .read, .join, .cancelJoin, .apply, .finishLeave, .reserve, .releaseSeat: return true
        default: return false
        }
    }
    public func request(token: String?, fields: [String:String] = [:], body: Value? = nil, image: Data? = nil) throws -> URLRequest {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "xuegong.jhc.cn"
        address.path = rawValue
        if method == "GET" && !fields.isEmpty {
            address.queryItems = fields.keys.sorted().map { URLQueryItem(name:$0,value:fields[$0]) }
            address.percentEncodedQuery = address.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        }
        guard let url = address.url else { throw CampusError.unsafe }
        var r = URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:20)
        r.httpMethod = method
        r.setValue("application/json", forHTTPHeaderField:"Accept")
        if self != .login && self != .sms {
            guard let token, !token.isEmpty else { throw CampusError.expired }
            r.setValue(token,forHTTPHeaderField:"Authorization")
        }
        if self == .upload {
            guard let image, !image.isEmpty, image.count <= 5_000_000 else { throw CampusError.malformed }
            let boundary = UUID().uuidString
            var data = Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"proof.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8)
            data.append(image)
            data.append(Data("\r\n--\(boundary)--\r\n".utf8))
            r.httpBody = data
            r.setValue("multipart/form-data; boundary=\(boundary)",forHTTPHeaderField:"Content-Type")
        } else if method != "GET" {
            r.httpBody = try JSONEncoder().encode(body ?? .map(fields.mapValues(Value.string)))
            r.setValue("application/json;charset=UTF-8",forHTTPHeaderField:"Content-Type")
        }
        return r
    }
}

// 登录凭据只属于固定的学校端点。网页和二维码永远不能指定 API 的目标地址。
private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
public final class SchoolAPI: Sendable {
    private let session: URLSession
    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForResource = 40
        session = URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
    }
    public func cancel() { session.invalidateAndCancel() }
    public func call(_ endpoint: Endpoint, token: String? = nil, fields: [String:String] = [:],
                     body: Value? = nil, image: Data? = nil) async throws -> Value {
        let req = try endpoint.request(token:token,fields:fields,body:body,image:image)
        try Task.checkCancellation()
        do {
            let (bytes, response) = try await session.data(for:req)
            guard let http = response as? HTTPURLResponse, bytes.count <= 8_388_608 else { throw CampusError.malformed }
            return try Value.response(bytes, status: http.statusCode, endpoint: endpoint)
        } catch let issue as AttendanceIssue {
            throw issue
        } catch let e as CampusError {
            if e == .expired || e == .refused { throw e }
            throw endpoint.changesRecords ? CampusError.unknownResult : e
        } catch {
            if endpoint.changesRecords { throw CampusError.unknownResult }
            if Task.isCancelled { throw CancellationError() }
            throw CampusError.disconnected
        }
    }
    deinit { session.invalidateAndCancel() }
}

public enum SchoolWeb {
    public static func address(_ string: String) -> URL? {
        guard let c = URLComponents(string:string), c.scheme?.lowercased() == "https",
              c.user == nil, c.password == nil, (c.port ?? 443) == 443,
              let host = c.host?.lowercased(), host == "jhc.cn" || host.hasSuffix(".jhc.cn"),
              !string.lowercased().contains("token=") else { return nil }
        return c.url
    }
}
