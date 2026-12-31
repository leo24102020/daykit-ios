import SwiftUI
import WidgetKit
import AppIntents

struct Settings: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Моя серия"
    @Parameter(title:"Ключ виджета") var access: String?
}
struct Entry: TimelineEntry {
    let date:Date
    let label:String
}
struct Status: Decodable { let streak:Int; let done:Bool }
struct Provider: AppIntentTimelineProvider {
    func placeholder(in context:Context) -> Entry {Entry(date:Date(),label:"7 дн. · Готово ✓")}
    func snapshot(for configuration:Settings,in context:Context) async -> Entry {placeholder(in:context)}
    func read(_ settings:Settings) async -> String {
        guard let key=settings.access?.trimmingCharacters(in:.whitespacesAndNewlines),key.count==43,
              let base=Bundle.main.object(forInfoDictionaryKey:"StartURL") as? String,
              let url=URL(string:base+"api/widget"),url.scheme=="https" else {return "Укажи ключ в настройках виджета"}
        var request=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:10)
        request.setValue(key,forHTTPHeaderField:"X-Widget-Key")
        do {
            let (data,response)=try await URLSession.shared.data(for:request)
            if (response as? HTTPURLResponse)?.statusCode==401 {return "Обнови ключ в профиле"}
            let state=try JSONDecoder().decode(Status.self,from:data)
            return "\(state.streak) дн. · "+(state.done ? "Готово ✓":"К публикации")
        } catch {return "Нет связи"}
    }
    func timeline(for configuration:Settings,in context:Context) async -> Timeline<Entry> {
        let label=await read(configuration)
        return Timeline(entries:[Entry(date:Date(),label:label)],policy:.after(Date().addingTimeInterval(900)))
    }
}
@main struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind:"DailyStreak",intent:Settings.self,provider:Provider()){ entry in
            VStack(alignment:.leading,spacing:7){
                Image(systemName:"flame.fill").font(.largeTitle).foregroundStyle(.orange)
                Text(Bundle.main.object(forInfoDictionaryKey:"CFBundleDisplayName") as? String ?? "DayKit").font(.headline)
                Text(entry.label).font(.subheadline.bold()).minimumScaleFactor(0.7)
            }.foregroundStyle(Color(red:0.19,green:0.14,blue:0.28))
             .containerBackground(for:.widget){Color(red:1,green:0.95,blue:0.87)}
        }.configurationDisplayName("Моя серия").description("Серия и публикация за сегодня").supportedFamilies([.systemSmall,.systemMedium])
    }
}
