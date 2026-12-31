import SwiftUI
import WidgetKit
struct Entry: TimelineEntry {
    let date:Date
    let label:String
}
struct Provider: TimelineProvider {
    func placeholder(in context:Context) -> Entry {Entry(date:Date(),label:"🔥 7 дн. · Готово ✓")}
    func current() -> Entry {Entry(date:Date(),label:Snapshot.read()?.label ?? "Открыть DayKit")}
    func getSnapshot(in context:Context,completion:@escaping (Entry)->Void){completion(current())}
    func getTimeline(in context:Context,completion:@escaping (Timeline<Entry>)->Void){
        completion(Timeline(entries:[current()],policy:.after(Date().addingTimeInterval(1800))))
    }
}
@main struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"DailyStreak",provider:Provider()){ entry in
            VStack(alignment:.leading,spacing:6){
                Image(systemName:"flame.fill").resizable().scaledToFit().frame(height:58).clipShape(RoundedRectangle(cornerRadius:15))
                Text("DayKit").font(.headline)
                Text(entry.label).font(.subheadline.bold()).minimumScaleFactor(0.7)
            }.foregroundStyle(Color(red:0.19,green:0.14,blue:0.28))
             .containerBackground(for:.widget){Color(red:1,green:0.95,blue:0.87)}
        }.configurationDisplayName("Моя серия").description("Серия и публикация за сегодня").supportedFamilies([.systemSmall,.systemMedium])
    }
}
