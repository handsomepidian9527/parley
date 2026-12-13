// macOS development target, never shipped in the iOS application.
// Real production SwiftUI content; navigation/tab/search and UIKit controls are schematic.
// No booted Simulator, networking, live credentials or user database.
import AppKit
import SwiftUI

enum Shot: String, CaseIterable {
  case rooms, empty, sample, debate, decisions, inbox, review, settings, privacy
  var title:String {
    switch self {
    case .rooms:return "房間"
    case .empty:return "新想法"
    case .sample,.debate:return "發版時程"
    case .decisions:return "決策與異議"
    case .inbox:return "收件匣"
    case .review:return "送出前核對"
    case .settings:return "設定"
    case .privacy:return "隱私權政策"
    }
  }
  var tab:Int? { [.rooms,.decisions,.inbox].firstIndex(of:self) }
  var room:Bool { [.sample,.empty,.debate].contains(self) }
}

@MainActor struct Fixture {
  let d=Desk()
  let ui=HomeState()
  let p:Preview
  init(_ shot:Shot) throws {
    let release=Room(project:"build",title:"產品討論",id:"ship",name:"發版時程")
    let beta=Room(project:"build",title:"產品討論",id:"beta",name:"測試名單")
    let palette=Room(project:"build",title:"產品討論",id:"color",name:"新版配色")
    let remote=Room(project:"lab",title:"研究室",id:"field",name:"駕駛訪談")
    let article=Room(project:"lab",title:"研究室",id:"paper",name:"研究摘要")
    let notes=Room(project:"personal",title:"個人筆記",id:"notes",name:"新想法")
    let rooms=[release,beta,palette,remote,article,notes]
    var b=Notebook(room:release)
    let first=try b.add("週五上線",kind:"decision")
    _=try b.add("週五太趕，驗收剩半天。",kind:"dissent",author:"同伴 B（範例）",source:"model",refs:[first])
    _=try b.add("改成週一上線",kind:"decision",old:[first])
    let a=try b.add("改成週一上線，如何控制風險？",kind:"ask")
    let answer=try b.add("先開放 10% 的使用者，觀察錯誤率再擴大。",kind:"answer",author:"openai",source:"model",parent:a)
    var q=b.query
    q["question"]="請挑戰這個回答，保留原先反對的理由。"
    q["destination"]="anthropic"
    q["endpoint"]="https://gateway.example.invalid"
    q["refs"]=[answer]
    let preview=try b.call("preview",["query":q])
    p=Preview(query:q,proof:preview.obj("preview"),estimate:preview["tokens"] as? Int ?? 0)
    let ask=try b.add(q.str("question"),kind:"ask",refs:[answer])
    _=try b.add("10% 不一定涵蓋舊裝置，應先按系統版本分組。",kind:"answer",author:"anthropic",source:"model",parent:ask)
    b.room=beta
    _=try b.add("先邀請校內使用者",kind:"decision")
    _=try b.add("直接開放公開測試",kind:"decision")
    b.room=palette
    _=try b.add("主色採用深海藍",kind:"decision")
    b.room=remote
    let visit=try b.add("先訪談通勤族，再找新手駕駛",kind:"decision")
    _=try b.add("也要涵蓋第一次開車的人。",kind:"dissent",author:"同伴 B",source:"model",refs:[visit])
    b.room=article
    _=try b.add("保留地圖範例，精簡技術細節",kind:"note")
    b.room = shot == .empty ? notes:release
    d.rooms=rooms
    d.book=b
    var timeline=try b.call("view",["query":NSNull()]).list("timeline")
    for i in timeline.indices {
      timeline[i]["at"]=Int(Date().timeIntervalSince1970*1000)-((timeline[i].str("room")=="ship" ? 10:80)-i)*60000
    }
    d.library=Dictionary(grouping:timeline,by:\.roomKey)
    d.rows=d.library[b.room.roomKey] ?? []
    if shot == .sample {d.rows=Array(d.rows.prefix(3))}
    if shot == .empty {d.rows=[]}
    if shot == .sample {d.input="哪一句改過了？當時 B 為什麼反對？"}
    d.inbox=[Incoming(id:URL(fileURLWithPath:"fixture-1"),text:"發版時程要留一天給驗收，週五下午可能不夠。"),
             Incoming(id:URL(fileURLWithPath:"fixture-2"),text:"https://example.org/research"),
             Incoming(id:URL(fileURLWithPath:"fixture-3"),text:"新版配色也要在戶外測試一下。")]
  }
}
struct Plate:View {
  let shot:Shot
  let f:Fixture
  let t:Tones
  var d:Desk{f.d}
  var ui:HomeState{f.ui}
  var top:some View {
    VStack(spacing:8){
      ZStack {
        Text(shot.title).font(TypeScale.body.bold())
        HStack(spacing:16){
          if shot.room || shot == .privacy{ Image(systemName:"chevron.left").font(.title3)}
          if shot == .review { Text("取消") }
          Spacer()
          if shot == .rooms { Image(systemName:"plus") }
          if shot == .settings { Text("完成") }
          else if shot != .review && shot != .privacy {
            Image(systemName:"ellipsis.circle")
            Image(systemName:"gearshape")
          }
        }.foregroundStyle(t.action)
      }.frame(height:44)
      if shot == .rooms{
        HStack{Image(systemName:"magnifyingglass");Text("搜尋房間、專案或決定");Spacer()}
          .font(TypeScale.body).foregroundStyle(t.quiet).padding(.horizontal,12).frame(height:40).paper(t.card,14)
      }
    }.padding(.horizontal,18).padding(.top,34)
  }
  @ViewBuilder var bottom:some View {
    if let tab=shot.tab {
      HStack(spacing:0){
        tabGlyph("房間","bubble.left.and.bubble.right",tab==0)
        tabGlyph("決策與異議","checkmark.seal",tab==1)
        tabGlyph("收件匣","tray",tab==2).overlay(alignment:.topTrailing){
          Text("\(d.inbox.count)").font(TypeScale.compact.bold()).foregroundStyle(t.onAction).frame(width:19,height:19)
            .background(t.action,in:Circle()).padding(.trailing,37)
        }
      }.padding(.top,8).padding(.bottom,23).background(t.card)
    } else if shot.room { Composer(d:d,ui:ui).padding(.bottom,22) }
    else if shot == .review {ReviewControls(d:d,p:f.p,now:Date()).padding(.bottom,22)}
  }
  func tabGlyph(_ label:String,_ icon:String,_ selected:Bool)->some View {
    VStack(spacing:5){Image(systemName:icon).font(.system(size:21));Text(label).font(TypeScale.compact)}
      .foregroundStyle(selected ? t.action:t.quiet).frame(maxWidth:.infinity)
  }
  @ViewBuilder var content:some View{
    switch shot{
    case .rooms: RoomIndex(d:d,ui:ui)
    case .decisions: Decisions(d:d,ui:ui)
    case .empty: EmptyRoom(d:d).padding(.horizontal,16).padding(.top,54)
    case .sample,.debate:
      VStack(spacing:12){
        ForEach(d.rows.reversed(),id:\.eventID){row in Entry(d:d,ui:ui,row:row)}
      }.padding(.horizontal,16).padding(.vertical,8)
    case .inbox:
      VStack(spacing:12) {
        InboxLead(d:d)
        ForEach(d.inbox){item in Envelope(d:d,ui:ui,item:item)}
      }.padding(.horizontal,16)
    case .settings: SettingsIndex(clear:{},sending:false)
    case .review: ReviewContent(p:f.p)
    case .privacy: PolicyBody(page:.privacy).background(t.card)
    }
  }
  var body:some View{
    VStack(spacing:0){
      top
      if shot.room {Board(d:d,ui:ui)}
      GeometryReader{g in
        content.frame(width:g.size.width).fixedSize(horizontal:false,vertical:true)
          .frame(width:g.size.width,height:g.size.height,alignment:.top).clipped()
      }
      bottom
    }.frame(width:393,height:852).typePage(t)
      .environment(\.colorScheme,t.scheme).environment(\.locale,Locale(identifier:"zh_Hant_TW"))
  }
}

@main struct Render {
  @MainActor static func write<V:View>(_ view:V,to url:URL) throws {
    let renderer=ImageRenderer(content:view)
    renderer.scale=2
    guard let image=renderer.cgImage, image.width==786,image.height==1704,
          let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else {
      throw CocoaError(.coderInvalidValue)
    }
    try data.write(to:url,options:.atomic)
    print(url.lastPathComponent,data.count)
  }
  @MainActor static func main() throws{
    let directory=URL(fileURLWithPath:"docs/previews/main")
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    for shot in Shot.allCases{
      let f=try Fixture(shot)
      for mode in [ColorScheme.light,.dark] {
        let url=directory.appending(path:"\(shot.rawValue)-\(mode == .light ? "light":"dark").png")
        try write(Plate(shot:shot,f:f,t:Tones(mode)),to:url)
      }
    }
  }
}
