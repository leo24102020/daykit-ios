import SwiftUI
import WebKit
import WidgetKit
import UserNotifications

@MainActor final class Session: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let home = URL(string:Bundle.main.object(forInfoDictionaryKey:"StartURL") as? String ?? "https://example.org/")!
    let view = WKWebView()
    @Published var summary = Snapshot.read()?.label ?? "DayKit"
    @Published var failed = false
    override init() {
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.scrollView.contentInsetAdjustmentBehavior = .never
        reload()
    }
    func reload() { failed = false; view.load(URLRequest(url:home)) }
    func trusted(_ url: URL?) -> Bool { url?.absoluteString.hasPrefix(home.absoluteString) == true }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
        let url = action.request.url
        if trusted(url) { decisionHandler(.allow); return }
        decisionHandler(.cancel)
        if let url, url.scheme == "https", action.navigationType == .linkActivated { UIApplication.shared.open(url) }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as NSError).code != NSURLErrorCancelled { failed = true }
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool)->Void) {
        guard let controller = view.window?.rootViewController, controller.presentedViewController == nil else {completionHandler(false); return}
        let alert = UIAlertController(title:"DayKit",message:message,preferredStyle:.alert)
        alert.addAction(UIAlertAction(title:"Отмена",style:.cancel){ _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title:"Подтвердить",style:.default){ _ in completionHandler(true) })
        controller.present(alert, animated:true)
    }
    func sample() {
        guard trusted(view.url) else {return}
        let js = """
        (()=>{try{if(account)return JSON.stringify({count:account.streak,date:account.today,zone:account.zone,done:!!done});
        if(document.querySelector('section:not([inert]) form [name=email]'))return 'logout'}catch(e){}})()
        """
        view.evaluateJavaScript(js) { [weak self] value, _ in
            guard let self, self.trusted(self.view.url), let text = value as? String else { return }
            if text == "logout" {
                self.summary = "DayKit"
                guard Snapshot.store?.data(forKey:"daily") != nil else {return}
                Snapshot.store?.removeObject(forKey:"daily")
                UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["daily"])
            } else {
                let data = Data(text.utf8)
                guard let snap = try? JSONDecoder().decode(Snapshot.self,from:data) else {return}
                self.summary = snap.label
                guard Snapshot.store?.data(forKey:"daily") != data else {return}
                Snapshot.store?.set(data,forKey:"daily")
            }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
struct Browser: UIViewRepresentable {
    let session: Session
    func makeUIView(context:Context) -> WKWebView {session.view}
    func updateUIView(_ uiView:WKWebView, context:Context) {}
}
struct Reminder: View {
    @State private var date = Date()
    @State private var result = ""
    var body: some View {
        VStack(spacing:18){
            Text("Ежедневное напоминание").font(.headline)
            DatePicker("Время",selection:$date,displayedComponents:.hourAndMinute)
            Button("Включить"){
                Task {
                    do {
                        let center = UNUserNotificationCenter.current()
                        guard try await center.requestAuthorization(options:[.alert,.sound]) else {result = "Разреши уведомления в настройках";return}
                        let content = UNMutableNotificationContent()
                        content.title = "Пора проверить серию"
                        content.body = "Проверь сегодняшнюю публикацию"
                        content.sound = .default
                        let time = Calendar.current.dateComponents([.hour,.minute],from:date)
                        try await center.add(UNNotificationRequest(identifier:"daily",content:content,trigger:UNCalendarNotificationTrigger(dateMatching:time,repeats:true)))
                        result = "Напоминание включено"
                    } catch { result = error.localizedDescription }
                }
            }.buttonStyle(.borderedProminent)
            Button("Выключить"){UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:["daily"]);result = "Выключено"}
            Text(result)
        }.padding().presentationDetents([.medium])
    }
}
@main struct DayKit: App {
    @StateObject private var session = Session()
    @State private var reminder = false
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            VStack(spacing:0){
                HStack {
                    Button(session.summary){session.reload()}
                    Spacer()
                    Button("Напомнить"){reminder = true}
                }.padding(12).font(.subheadline.bold())
                if session.failed {Spacer();Button("Повторить загрузку"){session.reload()};Spacer()}
                else {Browser(session:session)}
            }.tint(.orange).sheet(isPresented:$reminder){ Reminder() }
            .onReceive(Timer.publish(every:3,on:.main,in:.common).autoconnect()){_ in if phase == .active {session.sample()} }
        }
    }
}
