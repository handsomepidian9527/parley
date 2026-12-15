// macOS development target, never shipped in the iOS application.
// Real production SwiftUI content; navigation/tab/search and UIKit controls are schematic.
// No booted Simulator, networking, live credentials or user database.
import AppKit
import SwiftUI

enum Shot: String, CaseIterable {
  case rooms, empty, sample, debate, decisions, inbox, review, settings, privacy
  case first, found, disconnected, local, plan, settingsTail = "settings-end"
  case helpers, helperReview = "helper-review", helperResult = "helper-result", helperOffline = "helper-offline"
  static let novice: [Shot] = [.first,.empty,.sample,.found,.disconnected,.local]
  var demo: Bool { self == .sample || self == .found }
  var sheet: Bool { [.review,.disconnected,.local,.helperReview,.helperOffline].contains(self) }
  var title:String {
    switch self {
    case .first,.rooms:return "房間"
    case .empty:return Room.first.name
    case .sample,.found:return "三句範例"
    case .helpers,.helperResult,.debate:return "發版時程"
    case .disconnected:return "送出前核對"
    case .local:return "本機記憶"
    case .decisions:return "決策與異議"
    case .inbox:return "收件匣"
    case .helperReview,.helperOffline,.review:return "送出前核對"
    case .settings,.settingsTail:return "設定"
    case .plan:return "方案比較"
    case .privacy:return "隱私權政策"
    }
  }
  var tab:Int? { self == .first ? 0 : [.rooms,.decisions,.inbox].firstIndex(of:self) }
  var room:Bool { [.empty,.debate,.helpers,.helperResult].contains(self) }
}

@MainActor struct Fixture {
  let d=Desk()
  let ui=HomeState()
  let p:Preview
  init(_ shot:Shot) throws {
    if shot.demo || shot == .first || shot == .empty {
      p=Preview(query:[:],proof:[:],estimate:0)
      if shot.demo {
        d.sample()
        guard let demo=d.demo else { throw CocoaError(.coderInvalidValue) }
        demo.found = shot == .found
      }
      return
    }
    let release=Room(project:"build",title:"產品討論",id:"ship",name:"發版時程")
    let beta=Room(project:"build",title:"產品討論",id:"beta",name:"測試名單")
    let palette=Room(project:"build",title:"產品討論",id:"color",name:"新版配色")
    let remote=Room(project:"lab",title:"研究室",id:"field",name:"駕駛訪談")
    let article=Room(project:"lab",title:"研究室",id:"paper",name:"研究摘要")
    let notes=Room(project:"personal",title:"個人筆記",id:"notes",name:"新想法")
    let rooms=[release,beta,palette,remote,article,notes]
    var b=Notebook(room:release)
    if [.helpers,.helperResult,.helperReview,.helperOffline].contains(shot) {
      let line=try b.add("週一下班前開放所有裝置。",kind:"note")
      let one="小點：找出時程風險", two="小林：檢查測試覆蓋率"
      let _=try b.add(one,kind:"review",author:"Parley 助手",local:true)
      let selected=try b.add(two,kind:"review",author:"Parley 助手",local:true)
      let question="有什麼盲點？"
      d.input=question
      d.replyIDs=[line]
      func make(_ role:String)->String { "助手：\(role)\n請獨立審查這個問題：\(question)" }
      var q=b.query
      q["question"]=make(two)
      q["destination"]="anthropic"
      q["endpoint"]=shot == .helperOffline ? "" : "https://gateway.example.invalid"
      q["refs"]=[line]
      q["classes"]=["note"]
      q["helper"]=selected
      let packet=try b.call("preview",["query":q])
      p=Preview(query:q,proof:packet.obj("preview"),estimate:packet["tokens"] as? Int ?? 0)
      if shot == .helperResult {
        for (role,provider,response) in [(one,"openai","模擬：下班後誰能處理回報？"),(two,"anthropic","模擬：舊裝置也測過了嗎？")] {
          let ask=try b.add(make(role),kind:"ask",refs:[line],local:true)
          _=try b.add(response,kind:"answer",author:provider,source:"model",parent:ask,local:true)
        }
      }
      d.book=b
      d.rows=try b.call("view").list("timeline")
      d.library=[release.roomKey:d.rows]
      d.rooms=[release]
      return
    }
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
    if shot == .disconnected || shot == .local {
      q["destination"]=shot == .local ? "local" : "anthropic"
      q["endpoint"]=nil
      q["question"]="哪一天上線？當時 B 反對哪個日期？"
      q["refs"]=[String]()
    }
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
    b.room = release
    d.rooms=rooms
    d.book=b
    var timeline=try b.call("view",["query":NSNull()]).list("timeline")
    for i in timeline.indices {
      timeline[i]["at"]=Int(Date().timeIntervalSince1970*1000)-((timeline[i].str("room")=="ship" ? 10:80)-i)*60000
    }
    d.library=Dictionary(grouping:timeline,by:\.roomKey)
    d.rows=d.library[b.room.roomKey] ?? []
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
        HStack(spacing:12) {
          if shot.room {
            Image(systemName:"chevron.left").font(.title3)
            Text(shot.title).foregroundStyle(t.ink).font(TypeScale.body.bold())
            Spacer()
            Text("＋助手").font(TypeScale.small)
          }
          if !shot.room { Spacer() }
          if shot.room { Image(systemName:"ellipsis.circle"); Image(systemName:"gearshape") }
        }.foregroundStyle(t.action)
        if !shot.room {
        Text(shot.title).font(TypeScale.body.bold())
        HStack(spacing:16){
          if shot == .privacy || shot == .plan { Image(systemName:"chevron.left").font(.title3)}
          if shot.sheet { Text("取消") }
          Spacer()
          if shot.tab == 0 { Image(systemName:"plus") }
          if shot == .settings || shot == .settingsTail || shot.demo { Text("完成") }
          else if !shot.sheet && shot != .privacy && shot != .plan {
            Image(systemName:"ellipsis.circle")
            Image(systemName:"gearshape")
          }
        }.foregroundStyle(t.action)
        }
      }.frame(height:44)
      if shot.tab == 0 {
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
            .background(t.action,in:Circle()).padding(.trailing,37).opacity(d.inbox.isEmpty ? 0:1)
        }
      }.padding(.top,8).padding(.bottom,23).background(t.card)
    } else if shot.room { MessageBar(d:d,ui:ui).padding(.bottom,22) }
    else if shot.sheet {ReviewControls(d:d,p:f.p,now:Date()).padding(.bottom,22)}
  }
  func tabGlyph(_ label:String,_ icon:String,_ selected:Bool)->some View {
    VStack(spacing:5){Image(systemName:icon).font(.system(size:21));Text(label).font(TypeScale.compact)}
      .foregroundStyle(selected ? t.action:t.quiet).frame(maxWidth:.infinity)
  }
  @ViewBuilder var content:some View{
    switch shot{
    case .rooms,.first: RoomIndex(d:d,ui:ui)
    case .decisions: Decisions(d:d,ui:ui)
    case .empty,.debate,.helperResult: ChatTimeline(d:d,ui:ui,wide:false)
    case .sample,.found:
      if let demo=d.demo { DemoTimeline(example:demo,found:demo.found,reveal:{}) }
    case .helpers: SeatPicker(d:d,ui:ui)
    case .inbox:
      VStack(spacing:12) {
        InboxLead(d:d)
        ForEach(d.inbox){item in Envelope(d:d,ui:ui,item:item)}
      }.padding(.horizontal,16)
    case .settings,.settingsTail: SettingsIndex(clear:{},sending:false)
    case .plan: PlanNotes()
    case .helperReview,.helperOffline,.review,.disconnected,.local: ReviewContent(p:f.p)
    case .privacy: PolicyBody(page:.privacy).background(t.card)
    }
  }
  var body:some View{
    VStack(spacing:0){
      top
      if shot.room { content } else { GeometryReader{g in
        content.frame(width:g.size.width).fixedSize(horizontal:false,vertical:true)
          .frame(width:g.size.width,height:g.size.height,alignment:shot == .settingsTail ? .bottom : .top).clipped()
      } }
      bottom
    }.frame(width:393,height:852).typePage(t)
      .environment(\.colorScheme,t.scheme).environment(\.locale,Locale(identifier:"zh_Hant_TW"))
  }
}

// Design studies only. B/C are NOT additional modes in the app.
@MainActor struct Study: View {
  let kind: String
  let frame: Plate
  var t: Tones { frame.t }
  var rows: [Object] { frame.f.d.rows }
  var old: Object { rows[0] }
  var objection: Object { rows[1] }
  var now: Object { rows[2] }
  var question: Object { rows[3] }
  var first: Object { rows[4] }
  var follow: Object { rows[5] }
  var second: Object { rows[6] }
  func numeric(_ s: String, _ c: Color) -> some View {
    Text(s).font(.system(size: 12, weight: .semibold, design: .monospaced)).foregroundStyle(c)
  }
  func line(_ row: Object, _ number: String) -> some View {
    let style=t.speaker(row)
    return HStack(alignment: .top, spacing: 12) {
      numeric(number,t.quiet).padding(.top,2)
      VStack(alignment: .leading, spacing: 5) {
        HStack {
          Image(systemName: style.0).font(.system(size:13)).foregroundStyle(style.1)
          Text(row.author).font(TypeScale.small.bold()).foregroundStyle(style.1)
          Text(number=="07" ? "回應 OpenAI" : row.status=="ask" ? "提問" : "建議")
            .font(TypeScale.caption).foregroundStyle(t.quiet)
          Spacer()
          Text(row.clock).font(TypeScale.compact).monospacedDigit().foregroundStyle(t.quiet)
        }
        Text(verbatim:row.text).font(TypeScale.small).lineSpacing(2)
      }
    }.padding(.vertical,10).padding(.horizontal,13)
  }
  var ledger: some View {
    VStack(alignment:.leading,spacing:15) {
      HStack(spacing: 7) {
        Image(systemName:"square.stack.3d.up").foregroundStyle(t.action)
        Text("產品討論   /   發版時程").font(TypeScale.caption.bold())
        Spacer()
        numeric("07", t.action)
        Text("筆原句").font(TypeScale.caption).foregroundStyle(t.quiet)
      }.padding(.horizontal,3)
      VStack(alignment:.leading,spacing:11) {
        HStack {
          numeric("V02",t.ink)
          Text("現行決定").font(TypeScale.caption.bold()).foregroundStyle(t.ink)
          Spacer()
          Text(now.clock).font(TypeScale.caption).monospacedDigit().foregroundStyle(t.quiet)
        }
        Text(now.text).font(TypeScale.key)
        HStack(spacing:10) {
          numeric("V01",t.quiet)
          Text("已取代「\(old.text)」").font(TypeScale.small).foregroundStyle(t.quiet)
          Spacer()
          Text(old.clock).font(TypeScale.caption).monospacedDigit().foregroundStyle(t.quiet)
        }
        Divider()
        HStack(alignment:.top, spacing:10) {
          Image(systemName:"arrow.turn.up.right").frame(width:24)
          VStack(alignment:.leading,spacing:4) {
            Text("\(objection.author) 反對 V01 · \(old.text)").font(TypeScale.caption.bold())
            Text(objection.text).font(TypeScale.small).foregroundStyle(t.ink)
          }
        }.foregroundStyle(t.ink)
      }.padding(14).paper(t.card,12)
      HStack {
        Text("模型對質").font(TypeScale.small.bold())
        Spacer()
        Label("依時間",systemImage:"arrow.down").font(TypeScale.caption).foregroundStyle(t.quiet)
      }.padding(.horizontal,3)
      VStack(spacing:0) {
        line(question,"04")
        Divider().padding(.leading,39)
        line(first,"05")
        Divider().padding(.leading,39)
        line(follow,"06")
        Divider().padding(.leading,39)
        line(second,"07")
        Divider()
        HStack {
          Label("回到 05 原句",systemImage:"arrow.up.left").foregroundStyle(t.quiet)
          Spacer()
          Label("請 OpenAI 挑戰 · 先預覽",systemImage:"arrow.triangle.2.circlepath").foregroundStyle(t.action)
        }.font(TypeScale.caption.bold()).padding(.horizontal,14).frame(minHeight:44)
      }.paper(t.card,12)
      Text("V 代表決定版次，左欄數字對應房間內的原句順序。")
        .font(TypeScale.caption).foregroundStyle(t.quiet).padding(.horizontal,3)
    }.padding(.horizontal,16).padding(.top,10)
  }
  func speech(_ row:Object, leading:Bool) -> some View {
    let role=t.speaker(row)
    return VStack(alignment: .leading,spacing:10) {
      HStack(spacing:8){
        Image(systemName:role.0).font(TypeScale.body.bold())
        Text(row.author).font(TypeScale.body.bold())
        Spacer()
        Text(leading ? "提案" : "回應 OpenAI").font(TypeScale.caption.bold())
      }.foregroundStyle(role.1)
      Text(row.text).font(TypeScale.body).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
    }.padding(16).background(t.card, in: RoundedRectangle(cornerRadius:21))
      .overlay(alignment:leading ? .leading:.trailing){
        Capsule().fill(role.1).frame(width:4).padding(.vertical,19)
      }
      .padding(.trailing,leading ? 30:0).padding(.leading,leading ? 0:30)
  }
  var arena: some View {
    VStack(alignment:.leading,spacing:16) {
      VStack(alignment:.leading,spacing:8) {
        HStack {
          Label("現行決定",systemImage:"checkmark.seal.fill").font(TypeScale.caption.bold()).foregroundStyle(t.ink)
          Spacer()
          Text("取代「\(old.text)」").font(TypeScale.caption).foregroundStyle(t.quiet)
        }
        Text(now.text).font(TypeScale.title)
        Divider()
        Text("\(objection.author) 反對「\(old.text)」").font(TypeScale.caption.bold()).foregroundStyle(t.ink)
        Text(objection.text).font(TypeScale.small)
      }.padding(15).paper(t.card,19)
      VStack(alignment:.leading,spacing:9) {
        Text(question.text).font(TypeScale.body.bold())
        HStack(spacing:8){
          Text("先試 10%").foregroundStyle(t.action)
          Capsule().fill(t.action).frame(height:2)
          Image(systemName:"arrow.left.arrow.right").foregroundStyle(t.quiet)
          Capsule().fill(t.quiet).frame(height:2)
          Text("先按版本分組").foregroundStyle(t.quiet)
        }.font(TypeScale.caption.bold())
      }.padding(.horizontal,3)
      speech(first,leading:true)
      HStack(spacing:8) {
        Image(systemName:"arrow.turn.down.right").foregroundStyle(t.quiet)
        Text("我 · \(follow.text)").font(TypeScale.caption).foregroundStyle(t.quiet)
      }.padding(.leading,12)
      speech(second,leading:false)
      Text("兩則回覆都是建議，尚未更新決定。")
        .font(TypeScale.caption).foregroundStyle(t.quiet).frame(maxWidth:.infinity, alignment:.trailing)
      HStack {
        Spacer()
        Label("換 OpenAI 挑戰 · 先預覽",systemImage:"arrow.triangle.2.circlepath")
          .font(TypeScale.small.bold()).foregroundStyle(t.action).padding(.horizontal,16)
          .frame(minHeight:44).paper(t.wash,22)
      }
    }.padding(.horizontal,16).padding(.top,8)
  }
  var body:some View {
    VStack(spacing:0) {
      frame.top
      if kind=="B" {ledger} else {arena}
      Spacer(minLength:4)
      frame.bottom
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
  @MainActor static func main() async throws{
    if CommandLine.arguments.dropFirst().first == "--decision-before" { try await groupPlates(); return }
    if ["--relay","--simple","--map","--mcp","--personal","--smooth","--gemini","--native","--lines","--tools","--reflect","--dot-handoff","--blind","--received","--first-try","--decision-check","--batch-pair"].contains(CommandLine.arguments.dropFirst().first ?? "") {
      try await groupPlates()
      return
    }
    if CommandLine.arguments.dropFirst().first == "--variants" {
      let root=URL(fileURLWithPath:"docs/previews")
      let variants=root.appending(path:"variants")
      try FileManager.default.createDirectory(at:variants,withIntermediateDirectories:true)
      let fixture=try Fixture(.debate)
      guard fixture.d.rows.map(\.status)==["history","dissent","current","ask","answer","ask","answer"] else {
        throw CocoaError(.coderInvalidValue)
      }
      for mode in [ColorScheme.light,.dark] {
        let suffix=(mode == .light ? "light":"dark") + ".png"
        let data=try Data(contentsOf:root.appending(path:"main/debate-\(suffix)"))
        try data.write(to:variants.appending(path:"A-\(suffix)"),options:.atomic)
        for kind in ["B","C"] {
          let plate=Plate(shot:.debate,f:fixture,t:Tones(mode))
          try write(Study(kind:kind,frame:plate),to:variants.appending(path:"\(kind)-\(suffix)"))
        }
      }
      return
    }
    let directory=URL(fileURLWithPath:"docs/previews/main")
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    let shots: [Shot]
    switch CommandLine.arguments.dropFirst().first {
    case "--pair": shots=[.helpers,.helperResult,.settings,.settingsTail]
    case "--pair-large": shots=[.helpers,.helperResult,.settings]
    case "--helpers": shots=[.helpers,.helperReview,.helperOffline,.helperResult,.plan,.empty,.debate]
    case "--helpers-large": shots=[.helpers,.helperResult,.plan,.debate]
    case "--novice": shots=Shot.novice
    case "--settings": shots=[.settings,.settingsTail,.plan]
    case "--reading": shots=[.settings,.plan,.rooms,.review,.debate,.helpers,.helperResult]
    case "--targets": shots=[.rooms,.review,.local]
    case nil: shots=Shot.allCases
    default: throw CocoaError(.fileReadInvalidFileName)
    }
    for shot in shots {
      let f=try Fixture(shot)
      for mode in [ColorScheme.light,.dark] {
        let name=shot.rawValue+(TypeScale.previewLarge ? "-larger" : "")
        let url=directory.appending(path:"\(name)-\(mode == .light ? "light":"dark").png")
        try write(Plate(shot:shot,f:f,t:Tones(mode)),to:url)
      }
    }
  }
}

// True Parley components with an isolated notebook and real local simulation; no NSWindow is opened.
// ImageRenderer cannot paint NSToolbar, AppKit List/Form, UISplitViewController or inspector chrome.
// The scaffold below constrains real component bodies. It is not a screen capture of the running OS.
@MainActor struct NativePlate:View {
  @AppStorage("developerMode") var developerMode=false
  @ObservedObject var d:Desk
  @ObservedObject var ui:HomeState
  let wide:Bool
  var memory=false
  var seats=false
  @Environment(\.tones) var t
  var body:some View {
    HStack(spacing:0) {
      if wide {
        VStack(alignment:.leading,spacing:16){
          HStack{ Image(systemName:"sidebar.left"); Text("話題").font(TypeScale.key); Spacer(); Image(systemName:"square.and.pencil") }.frame(height:37)
          Label("找話題或決定",systemImage:"magnifyingglass").foregroundStyle(t.quiet).font(TypeScale.small).padding(9).frame(maxWidth:.infinity,alignment:.leading).paper(t.card,9)
          if developerMode { Label("決策總覽",systemImage:"checkmark.seal");Label("收件匣",systemImage:"tray") }
          Viewport{RoomIndex(d:d,ui:ui)}
          Spacer()
          Label("設定",systemImage:"gearshape").font(TypeScale.small)
        }.padding(16).frame(width:238).frost(t.side)
        Divider()
      }
      VStack(spacing:0) {
        HStack(spacing:wide ? 16:10){
          if !wide {Image(systemName:"chevron.left").foregroundStyle(t.action)}
          VStack(alignment:.leading) {
            Text(d.book.room.name).font(TypeScale.body.bold())
            if wide {Text(d.book.room.title).font(TypeScale.caption).foregroundStyle(t.quiet)}
          }
          Spacer()
          if d.line==nil {if developerMode || ui.discussion { SeatBadge(d:d) }
          if developerMode {Image(systemName:"sidebar.trailing").foregroundStyle(memory ? t.action:t.ink)}
          if !wide {Image(systemName:"gearshape")}}
        }.padding(.horizontal,wide ? 24:16).frame(height:wide ? 63:55).background(t.paperTone)
        Divider()
        Studio(d:d,ui:ui,wide:wide)
      }.overlay(alignment:.topTrailing) {
        if seats{
          SeatPicker(d:d,ui:ui).frame(width:318,height:419).paper(t.card,18)
          .padding(.trailing,wide ? 52:18).padding(.top,52)
        }
      }
      if memory && wide {
        Divider()
        MemoryPane(d:d,ui:ui,side:true).frame(width:315)
      }
    }
  }
}
@MainActor func groupPlates() async throws {
  let out=URL(fileURLWithPath:CommandLine.arguments.contains("--simple") ? "docs/previews/simple":"docs/previews/native")
  try FileManager.default.createDirectory(at:out,withIntermediateDirectories:true)
  let folder=URL(fileURLWithPath:".build/plates-\(UUID())")
  var d=Desk(folder:folder), ui=HomeState()
  let room=Room(project:"studio",title:"課間專題",id:"release",name:"上線前夜")
  var team=Team(members:Array(Member.catalog.prefix(3)))
  team.members[0].look=AvatarSpec(shape:0,palette:1,eyes:1,accessory:1)
  team.members[1].look=AvatarSpec(shape:1,palette:3,eyes:0,accessory:3)
  team.members[2].look=AvatarSpec(shape:3,palette:2,eyes:2)
  let simple = CommandLine.arguments.contains("--simple")
  let relay = CommandLine.arguments.contains("--relay")
  let largeReader = TypeScale.previewLarge && (simple || relay || ["--batch-pair","--received","--blind"].contains(CommandLine.arguments[1]))
  func images<V:View>(_ name:String,_ sheet:Bool=false,_ body:(Bool)->V) throws {
      for wide in [false,true] {for scheme in [ColorScheme.light,.dark] {try plate(body(wide),name,wide,scheme,sheet)}}
    }
  if CommandLine.arguments.contains("--simple") {
    let pro=UserDefaults.standard.bool(forKey:"developerMode")
    d.personalWire=PersonalWire(vault:.fixture())
    team.members=Array(team.members.prefix(2))
    team.members[0].name="小丘"
    team.members[1].name="小葵"
    if !pro {
      try images("first"){NativePlate(d:d,ui:ui,wide:$0)}
      d.sample()
      guard let demo = d.demo, d.rows.isEmpty else {throw Trouble(code:"trial")}
      try images("sample",true){ _ in VStack(spacing:0){ SheetTitle(name:"30 秒範例",caption:"完成"){}; Viewport { DemoTimeline(example:demo,found:false){} } } }
      d.demo=nil
    }
    guard d.select(room,team:team),ui.beginFirst(d) else {throw Trouble(code:"topic")}
    ui.jots[room.roomKey]="週五開放給全班"
    try ui.saveJot(d,"週五開放給全班",in:room.roomKey)
    guard d.here.heads.first?.text=="週五開放給全班",d.batch==nil,d.register.reports.isEmpty else {throw Trouble(code:"trial")}
    var n=d.book
    let friday=d.here.heads[0]
    _=try n.add("週五只剩半天驗收，來不及測試。",kind:"dissent",author:"小葵（範例）",source:"model",refs:[friday.eventID])
    _=try n.add("週一先找兩位同學試用",kind:"decision",old:[friday.eventID])
    try d.commit(n)
    if !pro {
      try d.jot("試用時，問問大家第一個注意到什麼。",room:room.roomKey)
      try images("points"){NativePlate(d:d,ui:ui,wide:$0)}
      guard RoomIndex(d:d,ui:ui).banner==nil else{throw Trouble(code:"trial")}
      d.inbox=[Incoming(id:folder.appending(path:"demo-share"),text:"試用後再討論")]
      try images("topics"){wide in
        Group { if wide {NativePlate(d:d,ui:ui,wide:true)} else {
          VStack{SheetTitle(name:"話題",caption:"新話題"){}; Label("找話題或決定",systemImage:"magnifyingglass").font(TypeScale.small).foregroundStyle(Tones().quiet);Viewport{RoomIndex(d:d,ui:ui)}}
        } }
      }
    }
    d.inbox=[]
    ui.discussion=true
    d.input="上線前該先檢查什麼？"
    d.address(team.members[0])
    d.startChat(ui)
    await d.job?.value
    guard d.register.reports.count==1 else { throw Trouble(code:"trial") }
    try images(pro ? "developer-discussion":"discussion"){NativePlate(d:d,ui:ui,wide:$0)}
    if pro {
      ui.sharing=true
      for scheme in [ColorScheme.light,.dark] {
        try plate(NativePlate(d:d,ui:ui,wide:true,memory:true),"developer-tools",true,scheme)
        try plate(MemoryPane(d:d,ui:ui,desktopPreview:false),"developer-tools",false,scheme)
      }
    } else {
      ui.enter(d,room,team.members[0].id)
      try images("private"){NativePlate(d:d,ui:ui,wide:$0)}
      ui.visit(d,room,chat:true)
      guard ui.discussion,d.line==nil else {throw Trouble(code:"trial")}
      try images("connect",true){wide in VStack(spacing:0){SheetTitle(name:"連接 AI"){};PersonalKeys(d:d,desktopPreview:wide)}}
    }
    try images(pro ? "developer-settings":"settings",true){wide in VStack(spacing:0) {SheetTitle(name:"設定"){};Viewport {SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)}}}
    if !pro {
      d.personalWire=PersonalWire(vault:.fixture(),fixture:{_ in throw Trouble(code:"no_send")})
      try d.personalWire.install(.openai,"sk-proj-"+String(repeating:"T",count:36))
      team.members[0].engine = .directOpenAI
      try d.replaceTeam(team)
      d.address(team.members[0])
      d.input="這個安排還漏掉了什麼？"
      d.submit(omit:true)
      guard let card=d.batch, !d.permitted(card), card.lanes.count==1, card.lanes[0].member.engine == .directOpenAI else {throw Trouble(code:"trial")}
      try images("confirm",true){_ in BatchPane(d:d,batch:card,ui:ui)}
      card.cancel()
      d.batch=nil
      d.reset()
    }
    // Simulate the result of earlier owner approval with local data only. No grant or service is created.
    guard let head=d.here.heads.first else {throw Trouble(code:"trial")}
    let previous=d.brief
    _=try d.mcp("fixture",room:room.roomKey,tool:"propose_memory",args:["text":"別忘了詢問哪個步驟最費時。",
      "event_id":head.eventID,"revision":head.receiptVersion,"idempotency_key":"previous"])
    guard let pending = d.offers.first else {throw Trouble(code:"trial")}
    try d.review(pending,accept:true)
    guard let note=d.rows.last,note.mask,note.uiAuthor(developer:pro).contains("MCP")==pro,d.brief==previous else {throw Trouble(code:"trial")}
    ui.sharing=false
    ui.discussion=true
    try images(pro ? "developer-source":"source"){NativePlate(d:d,ui:ui,wide:$0)}
    return
  }
  UserDefaults.standard.register(defaults:["developerMode":true]); ui.discussion=true
  if relay {
    let prefs=UserDefaults.standard
    prefs.register(defaults:["chat.autoRelay":true, "chat.relayLimit":3])
    guard prefs.bool(forKey:"developerMode"), prefs.bool(forKey:"chat.autoRelay"),
          d.select(room,team:team) else {throw Trouble(code:"trial")}
    try images("relay-settings",true){ _ in
      VStack(alignment:.leading){SheetTitle(name:"對話體驗"){}; RelayPreferences(d:d).padding(18);Spacer()}
    }
    try images("relay-entry"){ NativePlate(d:d,ui:ui,wide:$0) }
    let limit=prefs.integer(forKey:"chat.relayLimit")
    // Each ImageRenderer may deliver onDisappear. Recreate a real isolated session per frame.
    for stage in ["setup","running","stopped","result","preserve"] {
      if stage=="preserve" { try d.jot("週一找兩位同學試用",room:room.roomKey,decision:true) }
      for wide in [false,true] { for scheme in [ColorScheme.light,.dark] {
        let run=RelayEngine()
        if stage != "setup" {
          try run.beginTrial(d,question:"新功能該一次開放，還是先小規模試用？",ids:team.members.map(\.id),limit:limit,enabled:true)
          guard let first=run.request else {throw Trouble(code:"trial")}
          try run.nextTrial(first.id,in:d,enabled:true)
          if stage=="stopped" {
            run.endTrial(d)
            guard !run.running, run.summary==nil else {throw Trouble(code:"trial")}
          } else if stage != "running" {
            while let next=run.request { try run.nextTrial(next.id,in:d,enabled:true) }
            guard run.turns.count==limit, d.rows.count==(stage=="preserve" ? 1:0),
                  run.summary != nil, RelayReview(d,run)?.decision == (stage != "preserve")
            else {throw Trouble(code:"trial")}
          }
        }
        try plate(RelayPanel(d:d,run:run),"relay-" + stage,wide,scheme,true)
        run.endTrial(d)
      }}
    }
    return
  }
  if CommandLine.arguments.contains("--map") {
    let topic=Room(project:"studio",title:"課間專題",id:"beta",name:"開放試用")
    guard d.select(topic,team:team) else {throw Trouble(code:"select")}
    var n=d.book
    let old=try n.add("週五一次開放給全班。",kind:"decision")
    let reason=try n.add("週五只有半天驗收，還沒測過無障礙模式。",kind:"dissent",refs:[old])
    let now=try n.add("改週一先找兩位同學試用。",kind:"decision",refs:[reason],old:[old])
    try d.commit(n)
    ui.memory=true
    func captureMap(_ title:String,_ selection:String?=nil) throws {
      ui.atlas=(topic.roomKey,selection)
      for scheme in [ColorScheme.light,.dark] {
        try plate(NativePlate(d:d,ui:ui,wide:true,memory:true),title,true,scheme)
        try plate(MemoryPane(d:d,ui:ui,desktopPreview:false),title,false,scheme)
      }
    }
    guard let selected=d.topicNodes.first(where:{$0.eventID==now}) else { throw Trouble(code:"hidden") }
    try captureMap("map-topic")
    try captureMap("map-source",selected.receiptVersion)
    _=try n.add("先等校園網路驗收完成再開放。",kind:"decision")
    try d.commit(n)
    try captureMap("map-conflict")
    d.remove(now)
    try captureMap("map-withdrawn",selected.receiptVersion)
    return
  }
  if CommandLine.arguments.contains("--mcp") {
    guard d.select(room, team:team) else { throw Trouble(code:"select") }
    var n=d.book
    let old=try n.add("週五一次開放",kind:"decision")
    _=try n.add("週五只剩半天驗收。",kind:"dissent",refs:[old])
    let now=try n.add("週一分批上線",kind:"decision",old:[old])
    try d.commit(n)
    func inspector(_ name:String) throws {
      for scheme in [ColorScheme.light,.dark] {
        try plate(NativePlate(d:d,ui:ui,wide:true,memory:true),name,true,scheme)
      }
    }
    ui.sharing=true
    try inspector("mcp-access")
    guard let r=d.sharedMemory.first(where:{$0.eventID==now}) else {throw Trouble(code:"hidden")}
    let args:Object=["idempotency_key":"demo","text":"先請兩位同學試用，週一再開放給全班。","event_id":now,"revision":r.receiptVersion]
    _=try d.mcp("fixture",room:room.roomKey,tool:"propose_memory",args:args)
    try inspector("mcp-inbox")
    try d.review(d.offers[0],accept:true)
    ui.sharing=false
    try inspector("mcp-local")
    _=try d.mcp("fixture-2",room:room.roomKey,tool:"propose_memory",args:args)
    d.remove(now)
    ui.sharing=true
    try inspector("mcp-withdrawn")
    return
  }
  if CommandLine.arguments.contains("--personal") {
    d.personalWire = PersonalWire(vault:.fixture())
    team.members = Array(team.members.prefix(2))
    team.members[0].engine = .directOpenAI
    team.members[1].engine = .directAnthropic
    guard d.select(room,team:team) else {throw Trouble(code:"select")}
    try images("personal-settings",true){wide in
      VStack(spacing:0) {SheetTitle(name:"設定"){};Viewport {SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)}}
    }
    func keys() -> some View { VStack(spacing:0){SheetTitle(name:"個人直連"){};PersonalKeys(d:d)} }
    try images("personal-keys",true){_ in keys()}
    try d.personalWire.install(.openai,"sk-proj-"+String(repeating:"T",count:36))
    try images("personal-vault",true){_ in keys()}
    try d.personalWire.install(.anthropic,"sk-ant-api03-"+String(repeating:"V",count:36))
    d.input="合成試題：試用前要確認什麼？"
    d.address(nil)
    d.startChat(ui)
    await d.job?.value
    guard let direct=d.batch, direct.conversation==nil, direct.lanes.count==2, !d.permitted(direct) else {throw Trouble(code:"unconfigured")}
    try images("personal-review",true){_ in BatchPane(d:d,batch:direct,ui:ui)}
    direct.cancel()
    d.batch=nil
    try images("pair",true){wide in
      VStack(spacing:0){SheetTitle(name:"Mac 私人橋接"){};BridgeSettings(previewMac:wide)}
    }
    team.members[0].engine = .bridgeA
    team.members[1].engine = .bridgeB
    try d.replaceTeam(team)
    let p=MacPass(host:"mac.example.ts.net",id:UUID().uuidString,key:Data(repeating:4,count:32),until:Int(Date().timeIntervalSince1970)+120)
    let mock=GroupDraft(team:d.team,to:d.team.members.map(\.id),text:"合成試題：測試私人網路",refs:[],ticket:d.ticket,access:nil,bindings:[.bridgeA:try p.target(.bridgeA),.bridgeB:try p.target(.bridgeB)],omitNotes:true)
    let bridge=try Batch(mock,in:d.book,roster:d.register)
    precondition(bridge.conversation==nil && bridge.reserve==0 && !d.permitted(bridge))
    try images("pair-review",true){_ in BatchPane(d:d,batch:bridge,ui:ui)}
    bridge.cancel()
    for scheme in [ColorScheme.light,.dark] {
      let plan=PlanRun()
      plan.checkTrial=true
      plan.practice()
      await plan.trial?.value
      guard plan.exercise.contains("各記下") else {throw Trouble(code:"approval_invalid")}
      try plate(VStack(spacing:0){SheetTitle(name:"驗證登入"){};PlanLogin(model:plan)},"plan-exercise",true,scheme,true)
      try plate(VStack(spacing:0){SheetTitle(name:"本機工具與雙分身"){};ProfileEditor(d:d)},"agy-check",true,scheme,true)
    }
    precondition(d.register.reports.isEmpty && d.rows.isEmpty)
    return
  }
  if CommandLine.arguments.contains("--smooth") {
    team.members=Array(team.members.prefix(2))
    guard d.select(room,team:team) else {throw Trouble(code:"select")}
    var book=d.book
    _=try book.add("週一先邀 12 人試用。",kind:"decision")
    try d.commit(book)
    d.input="先小規模試用，需要準備什麼？"
    d.address(nil)
    d.startChat(ui)
    try await Task.sleep(for:.milliseconds(795))
    guard d.sending,d.batch==nil,d.fragments.count==2,d.register.reports.isEmpty else{throw Trouble(code:"stream")}
    try images("stream"){NativePlate(d:d,ui:ui,wide:$0)}
    await d.job?.value
    precondition(d.register.reports.count==2 && d.fragments.isEmpty)
    ui.enter(d,room,team.members[1].id)
    d.privateInput="只請你檢查手機版的可讀性。"
    d.startChat(ui)
    try await Task.sleep(for:.milliseconds(820))
    guard d.sending,d.fragments.count==1,d.batch==nil else{throw Trouble(code:"direct")}
    try images("stream-direct"){NativePlate(d:d,ui:ui,wide:$0)}
    d.halt();await d.job?.value
    precondition(d.fragments.isEmpty && d.compartment?.posts.count==1)
    d.message=nil
    ui.visit(d,room)
    try images("chat-settings",true){ wide in
      VStack(spacing:0){SheetTitle(name:"設定"){};Viewport{SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)}}
    }
    d.strict=true
    d.input="試用前要先確認哪兩個問題？"
    d.address(nil)
    d.startChat(ui)
    await d.job?.value
    guard let strict=d.batch else{throw Trouble(code:"strict")}
    try images("strict",true){_ in BatchPane(d:d,batch:strict,ui:ui)}
    strict.cancel()
    d.batch=nil
    d.strict=false
    d.reminder=500_000
    team.members[0].engine = .openai
    try d.replaceTeam(team)
    let access=Access(base:"https://gateway.invalid",token:String(repeating:"x",count:48),until:Date().addingTimeInterval(600),live:true)
    let raw=GroupDraft(team:d.team,to:[team.members[0].id],text:"試用前要先確認哪兩個問題？",refs:[],ticket:d.ticket,access:access,bindings:[:],omitNotes:true)
    let first=try Batch(raw,in:d.book,roster:d.register)
    precondition(d.remind(first) && !d.permitted(first))
    try images("budget",true){_ in BatchPane(d:d,batch:first,ui:ui)}
    d.reminder=0
    precondition(!d.remind(first) && !d.permitted(first))
    try images("first-send",true){_ in BatchPane(d:d,batch:first,ui:ui)}
    first.cancel()
    print("S1: local mock streams sampled mid-reply; direct interrupted. Built synthetic first-send card, never dispatched.")
    return
  }
  if CommandLine.arguments.contains("--decision-before") {
    guard d.select(room,team:team) else { throw Trouble(code:"select") }
    let current="週五讓所有人一起試用。", next="週一先邀 12 人試用，週三再開放給所有人。"
    ui.firstDecision(d)
    d.typed(current)
    d.submit()
    guard let prior=d.rows.first, prior.status=="current" else { throw Trouble(code:"seed") }
    let old=prior.eventID
    var discussion=d.book
    _=try discussion.add("週末沒有人值班。如果登入出問題，大家得等到週一才有人處理。",kind:"dissent",refs:[old])
    _=try discussion.add("試用名單有 12 位志願者，週一可以先邀他們。",kind:"note")
    try d.commit(discussion)
    let file=folder.appending(path:"parley.json"), baseline=try Data(contentsOf:file)
    let bar=MessageBar(d:d,ui:ui)
    ui.reply(d,prior,"decision")
    d.typed("週一分批試用。")
    precondition(bar.revising?.eventID==old && d.input=="週一分批試用。")
    d.typed(next)
    precondition(bar.revising?.text==current && d.input==next && d.old==[old])
    for wide in [true,false] { for scheme in [ColorScheme.light,.dark] {
      try plate(NativePlate(d:d,ui:ui,wide:wide),"revision-preview",wide,scheme)
    }}
    precondition((try? Data(contentsOf:file))==baseline && d.batch==nil && d.register.reports.isEmpty)
    return
  }
  if CommandLine.arguments.contains("--batch-pair"){
    func capture(_ name:String,_ pair:ReadingPair?=nil) throws {
      for wide in [true,false]{for scheme in [ColorScheme.light,.dark]{
        if let pair { try plate(ReadingPanel(d:d,pair:pair),name,wide,scheme,true) }
        else { try plate(NativePlate(d:d,ui:ui,wide:wide),name,wide,scheme) }
      }}
    }
    guard d.select(room,team:team) else{throw Trouble(code:"select")}
    ui.firstDecision(d)
    d.input="週一分批開放，每天觀察一次。"
    d.save()
    let old=d.rows[0].eventID
    d.input="第一批開始前，最值得檢查什麼？"
    for seat in team.members.prefix(2){d.address(seat)}
    d.submit()
    guard let preview=d.batch,preview.lanes.count==2,preview.reserve==0,preview.draft.access==nil,
      preview.lanes.allSatisfy({$0.member.engine == .mock && $0.quotes.map(\.eventID)==[old] && $0.pocket.notes.isEmpty})
    else{throw Trouble(code:"preview")}
    preview.cancel()
    await d.dispatch(preview)
    ui.tabulate(preview,in:d)
    precondition(d.register.reports.isEmpty && ui.totals.isEmpty && d.rows.count==1)
    d.message=nil
    d.submit()
    guard let approved=d.batch,approved.id != preview.id, approved.lanes.allSatisfy({$0.member.engine == .mock}) else{throw Trouble(code:"approval")}
    await d.dispatch(approved)
    let rows=d.rows,registry=d.register,last=rows.last!,mate=rows[rows.count-2],ask=last.str("parent")
    precondition(d.rows.count==4 && d.register.reports.count==2 && ui.pair(last,in:d)==nil)
    ui.tabulate(approved,in:d)
    guard let pair=ui.pair(last,in:d),let read=pair.resolve(d),read.question==approved.draft.text,!pair.shown else{throw Trouble(code:"blind_pair")}
    let file=folder.appending(path:"parley.json")
    let before=try Data(contentsOf:file)
    precondition(ui.pair(mate,in:d)==nil && read.replies.count==2 && pair.title.contains("模擬"))
    // Measure the production action, sheet header and label hit styles, not an accessibility tree.
    for width in [CGFloat(320),393,580] {
      let t=Tones()
      func box<V:View>(_ view:V) throws -> CGSize {
        let renderer=ImageRenderer(content:view.typePage(t).fixedSize(horizontal:false,vertical:true))
        renderer.scale=2
        guard let image=renderer.cgImage else{throw Trouble(code:"bounds")}
        return CGSize(width:CGFloat(image.width)/2,height:CGFloat(image.height)/2)
      }
      let reveal=try box(MainAction("揭曉兩位作者"){}.frame(width:width-36))
      let close=try box(Text("關閉").font(TypeScale.small.weight(.medium)).iconHit("關閉"))
      let title=try box(SheetTitle(name:pair.title){}.frame(width:width))
      let entry=try box(Label("隱去署名盲讀",systemImage:"eye.slash").minorAction(t))
      precondition(close.width>=44 && close.height>=44 && title.height>=close.height+14)
      precondition(reveal.width==width-36 && reveal.height>=48 && entry.height>=44 && entry.width<=width)
      print("Blind controls (pt), fixed +2=\(largeReader) width \(width) entry \(entry) close \(close) bar \(title) reveal \(reveal)")
    }
    try capture("blind-batch")
    ui.reading=pair
    try capture("blind-duo",pair)
    pair.shown=true
    guard let revealed=pair.resolve(d), revealed.replies.map(\.text)==read.replies.map(\.text) else{throw Trouble(code:"reveal")}
    for row in [mate,last] {
      precondition(revealed.replies.contains{$0.text==row.text && $0.by==row.author+" · 模擬"})
    }
    try capture("blind-authors",pair)
    ui.reading=nil
    precondition(d.register.reports.count==2 && !d.sending && d.batch==nil)
    let after=try Data(contentsOf:file)
    precondition(before==after && HomeState().pair(last,in:Desk(folder:folder))==nil)
    func fail(_ label:String) {
      precondition(pair.resolve(d)==nil && ui.pair(last,in:d)==nil,label)
      d.rows=rows; d.register=registry
    }
    for key in [old,ask,mate.eventID,last.eventID] {
      d.rows=rows.filter{$0.eventID != key};fail("missing "+key)
      for (field,value) in [("room","elsewhere"),("topic","another"),("project","away"),("status","foreign"),("body","changed"),("body","example.org/private")] {
        d.rows=rows.map{$0.eventID==key ? $0.merging([field:value]){_,v in v}:$0}
        fail("stale "+field)
      }
    }
    d.rows=rows+[mate];fail("extra")
    d.register.mentions[ask]=team.members.map(\.name);fail("three")
    ui.speakerID=team.members[0].id;fail("seat")
    ui.resetFilter();ui.filter="重點";fail("search")
    ui.resetFilter();d.line=team.members[0].id;fail("direct");d.line=nil
    for row in [mate,last]{
      let proof=registry.reports[row.eventID]!
      let initial=try JSONSerialization.jsonObject(with:JSONEncoder().encode(proof)) as! Object
      for (field,value) in ["protected":true,"noteCount":1,"request":UUID().uuidString,"batch":UUID().uuidString,"revision":UUID().uuidString,"reviewHash":"git","quotes":[],"statuses":[:],"mock":false,"forwarded":[old],"digest":"not-proof"] as Object{
        var changed=initial;changed[field]=value
        d.register.reports[row.eventID]=try JSONDecoder().decode(Receipt.self,from:sortedData(changed))
        fail(field)
      }
      d.register.reports[row.eventID]=nil;fail("missing report")
    }
    precondition(pair.resolve(d) != nil)
    d.remove(old)
    precondition(pair.resolve(d)==nil && ui.pair(last,in:d)==nil)
    try capture("blind-missing",pair)
    print("Same batch: cancelled 0; two fresh mock receipts; one last-reply entry; order/labels stable. Changed IDs, room, parent, source, quote, text, mock, private, stale, filter, three recipients, extra or missing answers all rejected. No writes or dispatch on read; deleted citation closes pair.")
    return
  }
  if CommandLine.arguments.contains("--gemini") {
    guard d.select(room,team:team) else {throw Trouble(code:"select")}
    let key=d.geminiKey, first="先讓兩位新手試用，記錄第一次卡住的位置。"
    let second="如果三人卡在同一步，暫停下一批。"
    let editor=PocketEditor()
    func capture(_ name:String,_ scope:String) throws {
      for wide in [true,false] {for scheme in [ColorScheme.light,.dark] {
        // A rendered sheet is torn down after each frame; onDisappear intentionally cancels its draft.
        if name=="gemini-confirm" || name=="gemini-dot" {try d.previewDot(scope,raw:editor.text)}
        try plate(DotPanel(d:d,key:scope,editor:editor),name,wide,scheme,true)
      }}
    }
    d.input="共用草稿，不會被取代"
    editor.text=first
    try capture("gemini-input",key)
    try capture("gemini-confirm",key)
    try d.confirmDot(d.previewDot(key,raw:first),raw:first)
    precondition(d.dotNotes(key).map(\.text)==[first] && d.batch==nil && d.rows.isEmpty)
    try d.confirmDot(d.previewDot(key,raw:second),raw:second)
    precondition(d.input=="共用草稿，不會被取代" && d.register.reports.isEmpty && d.register.pockets==nil)
    editor.text=""
    d=Desk(folder:folder)
    ui.visit(d,room)
    precondition(d.dotNotes(key).map(\.text)==[second,first] && d.inbox.isEmpty && d.previous.isEmpty)
    try capture("gemini-history",key)
    editor.text="https://example.invalid/share/test"
    editor.apply{try d.previewDot(key,raw:editor.text)}
    precondition(!editor.error.isEmpty && d.dotDraft==nil && d.dotNotes(key).count==2)
    try capture("gemini-rejected",key)
    ui.enter(d,room,team.members[0].id)
    let direct=d.compartment!.key
    precondition(d.dotNotes(key).isEmpty && d.dotNotes(direct).isEmpty)
    editor.text="下次先確認試用人數。"
    editor.apply{try d.previewDot(direct,raw:editor.text)}
    precondition(d.dotDraft?.key==direct)
    try capture("gemini-dot",direct)
    try d.confirmDot(d.previewDot(direct,raw:editor.text),raw:editor.text)
    ui.visit(d,room)
    precondition(d.dotNotes(direct).isEmpty && d.dotNotes(key).map(\.text)==[second,first])
    team.members.removeFirst()
    try d.replaceTeam(team)
    precondition(d.dotNotes(key).count==2 && d.batch==nil && d.rows.isEmpty && d.register.reports.isEmpty)
    d.remove(nil,confirmedWipe:true)
    let wiped=Desk(folder:folder)
    precondition(wiped.register.gemini==nil && wiped.register.pockets==nil && wiped.rows.isEmpty)
    print("Gemini: scoped re-open, original draft, rejected link, Dot isolation, seat removal, wipe passed. No calls.")
    return
  }
  if CommandLine.arguments.contains("--decision-check") {
    func capture(_ name: String, memory: Bool = false) throws {
      for wide in [true,false] { for scheme in [ColorScheme.light,.dark] {
        if memory && !wide {
          try plate(MemoryPane(d:d,ui:ui,desktopPreview:false),name,wide,scheme,true)
        } else {
          try plate(NativePlate(d:d,ui:ui,wide:wide,memory:memory),name,wide,scheme)
        }
      } }
    }
    guard d.select(room,team:team) else { throw Trouble(code:"storage") }
    ui.firstDecision(d)
    d.input="週五一次開放"
    d.save()
    let old=d.rows[0]
    d.input="這次上線要注意什麼？"
    d.address(team.members[0])
    d.submit()
    guard let plan=d.batch, plan.lanes.count==1, let lane=plan.lanes.first,
          lane.member.engine == .mock, lane.quotes.map(\.eventID)==[old.eventID],
          plan.reserve==0, lane.pocket.notes.isEmpty else {throw Trouble(code:"preview")}
    await d.dispatch(plan)
    guard let reply=d.rows.last, let report=d.register.reports[reply.eventID], report.mock,
          report.statuses?[old.eventID]=="current" else {throw Trouble(code:"source")}
    let id=reply.eventID, key=old.eventID
    precondition(d.changedDecision(for:id)==nil)
    try capture("decision-before")
    ui.reply(d,old,"decision")
    d.input="改週一分批上線"
    d.save()
    guard let change=d.changedDecision(for:id), change.old.eventID==key,
          change.now.eventID==d.rows.last?.eventID else {throw Trouble(code:"pair")}
    let file=folder.appending(path:"parley.json")
    let before=try Data(contentsOf:file)
    try capture("decision-after")
    ui.speakerID=report.member.id
    try capture("decision-seat")
    ui.resetFilter()
    try capture("decision-memory",memory:true)
    for event in [change.old,change.now] {
      d.jump(event.eventID)
      precondition(d.focus==event.eventID)
    }
    precondition(d.rows.count==4 && d.register.reports.count==1 && d.batch==nil && !d.sending)
    let after=try Data(contentsOf:file)
    precondition(before==after)
    let reopened=Desk(folder:folder)
    precondition(reopened.select(room) && reopened.changedDecision(for:id)?.old.eventID==key)
    let rows=d.rows
    for target in [key,change.now.eventID] {
      for (field,value) in [("room","elsewhere"),("project","other"),("topic","other"),("status","foreign"),
                            ("source","model"),("visibility","local"),("body","https://example.org/hidden")] {
        d.rows=rows.map{$0.eventID==target ? $0.merging([field:value]){_ ,v in v}:$0}
        precondition(d.changedDecision(for:id)==nil)
      }
      d.rows=rows.filter{$0.eventID != target}
      precondition(d.changedDecision(for:id)==nil)
    }
    d.rows=rows
    var broken=report
    for flag in [true,nil] as [Bool?] {
      broken.protected=flag
      d.register.reports[id]=broken
      precondition(d.changedDecision(for:id)==nil)
    }
    broken=report
    broken.statuses=[key:"history"]
    d.register.reports[id]=broken
    precondition(d.changedDecision(for:id)==nil)
    d.register.reports[id]=report
    precondition(d.changedDecision(for:id)?.now.eventID==change.now.eventID)
    d.remove(reply.str("parent"))
    precondition(d.changedDecision(for:id)==nil)
    print("Decision check: same public decision linked before and after replacement; two jump IDs, seat filter and reopen. Missing parent, missing decision, room/project/topic, foreign, masked, link, protected, missing flag and wrong original status rejected. Readback did not change storage or dispatch.")
    return
  }
  if CommandLine.arguments.contains("--first-try") {
    func capture(_ name:String) throws {
      for wide in [true,false] { for scheme in [ColorScheme.light,.dark] {
        if name=="try-review", let batch=d.batch {
          try plate(BatchPane(d:d,batch:batch,ui:ui),name,wide,scheme,true)
        } else if name=="model-options" {
          try plate(VStack(spacing:0){SheetTitle(name:"設定"){};Viewport{
            SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)
          }},name,wide,scheme,true)
        } else {
          try plate(NativePlate(d:d,ui:ui,wide:wide),name,wide,scheme)
        }
      } }
    }
    func noWrites(){
      precondition(!FileManager.default.fileExists(atPath:folder.appending(path:"parley.json").path))
      precondition(d.rooms==[.first] && d.rows.isEmpty && d.register.reports.isEmpty && !d.sending)
    }
    let seats=Array(d.team.members.prefix(2))
    precondition(ui.canTryPair(d) && seats.allSatisfy{$0.engine == .mock})
    try capture("try-start")
    try capture("model-options")
    d.input="原來的草稿"
    ui.tryPair(d)
    precondition(d.input=="原來的草稿" && d.mentions.isEmpty)
    d.input=""
    d.local=true; ui.tryPair(d)
    precondition(d.local && d.input.isEmpty)
    d.local=false; d.work=true; ui.tryPair(d)
    precondition(d.work && d.input.isEmpty)
    d.work=false; d.line=seats[0].id; d.privateInput="專線草稿"
    ui.tryPair(d)
    precondition(d.input.isEmpty && d.privateInput=="專線草稿")
    d.line=nil; d.kind="decision"; ui.tryPair(d)
    precondition(d.input.isEmpty && d.kind=="decision")
    d.reset();d.address(seats[1]);ui.tryPair(d)
    precondition(d.input.isEmpty && d.mentions==[seats[1].id])
    d.reset();ui.tryPair(d)
    let text=d.input
    precondition(!text.isEmpty && !ui.canTryPair(d) && d.mentions==seats.map(\.id) && d.batch==nil)
    noWrites()
    try capture("try-draft")
    d.submit()
    guard let cancelled=d.batch else{throw Trouble(code:"cancel-preview")}
    cancelled.cancel();d.batch=nil
    await d.dispatch(cancelled)
    precondition(d.input==text && d.mentions==seats.map(\.id))
    noWrites()
    d.submit()
    guard let stale=d.batch else{throw Trouble(code:"stale-preview")}
    d.typed("（範例）週一上線前，你們各會先檢查什麼？")
    await d.dispatch(stale)
    precondition(d.input != text && d.batch==nil)
    noWrites()
    d.submit()
    guard let approved=d.batch else{throw Trouble(code:"approve-preview")}
    precondition(approved.draft.text==d.input && approved.lanes.map(\.member)==seats)
    precondition(approved.draft.access==nil && approved.reserve==0 && approved.draft.bindings.isEmpty)
    precondition(approved.lanes.allSatisfy{$0.pocket.notes.isEmpty && $0.quotes.isEmpty && $0.member.engine == .mock})
    try capture("try-review")
    noWrites()
    await d.dispatch(approved)
    ui.tabulate(approved,in:d)
    precondition(d.register.reports.count==2 && d.rows.count==3 && ui.totals[approved.id]?.ids.count==2)
    precondition(d.register.reports.values.allSatisfy{$0.mock && $0.member.engine == .mock && $0.batch==approved.id})
    precondition(d.rows.first?.text==approved.draft.text && !ui.canTryPair(d))
    precondition(ui.pair(d.rows.last!,in:d)?.resolve(d)?.question==approved.draft.text)
    try capture("try-result")
    await d.dispatch(approved)
    precondition(Desk(folder:folder).register.reports.count==2 && d.rooms==[.first] && d.rows.count==3)
    d.line=seats[0].id
    precondition(d.privateInput=="專線草稿")
    let other=Desk(folder:URL(fileURLWithPath:".build/try-\(UUID())"))
    var changed=other.team
    changed.members[0].engine = .openai
    try other.replaceTeam(changed)
    ui.tryPair(other)
    precondition(other.input.isEmpty && !ui.canTryPair(other) && other.mentions.isEmpty && other.batch==nil)
    print("First try: no new room; existing drafts and custom roster protected; cancel/stale = 0 writes + 0 replies; one fresh confirmation = two built-in mocks, no extra replies on replay. Settings rows are static, no sign-in or credentials.")
    return
  }
  guard d.select(room,team:team) else {throw Trouble(code:"storage")}
  var n=d.book
  let old=try n.add("週五一次開放",kind:"decision")
  _=try n.add("週五驗收只剩半天。",kind:"dissent",author:"小林",source:"model",refs:[old])
  _=try n.add("改週一分批上線",kind:"decision",old:[old])
  try d.commit(n)
  d.input="週一上線，還有哪些風險？"
  d.address(nil)
  d.submit()
  guard let plan=d.batch else{throw Trouble(code:"storage")}
  await d.dispatch(plan)
  guard let report=d.rows.last?.eventID,d.register.reports.count==3 else{throw Trouble(code:"storage")}
  let form=SetupForm()
  form.name="上線前夜"
  form.project=room.project
  form.title=room.title
  form.team=team
  form.ready=true
  let create=GroupEditor(d:d,ui:ui,form:form)
  func plate<V:View>(_ view: V,_ name:String,_ wide:Bool,_ scheme:ColorScheme,_ sheet:Bool=false) throws {
    let narrow=(simple || relay) && largeReader && !wide
    if simple && largeReader {
      if wide && !["first","points","discussion","developer-discussion","developer-settings"].contains(name){return}
      if !wide && !["first","sample","points","discussion","private","settings","confirm","developer-settings","developer-discussion","source"].contains(name){return}
    }
    let w:CGFloat=wide ? 1280:narrow ? 320:393, h:CGFloat=wide ? 800:narrow ? 694:852
    let t=Tones(scheme)
    let content=ZStack{
      t.canvas
      if wide && sheet {
        if name.hasPrefix("blind-") {t.canvas.overlay(Color.black.opacity(0.16))}
        else {NativePlate(d:d,ui:ui,wide:true).overlay(Color.black.opacity(0.21))}
        view.frame(width:["create","avatars","studio","idle","blink","thinking"].contains(name) ? 540:(name.hasPrefix("blind-") || name.hasPrefix("relay-")) ? 580:(["backlinks","history","readback"].contains(name) || name.hasPrefix("dot-") || name.hasPrefix("gemini-") ? 500:680),height:750).clipShape(RoundedRectangle(cornerRadius:24)).paper(t.canvas,24)
      } else {view}
    }.frame(width:w,height:h).typePage(t).environment(\.colorScheme,scheme)
      .environment(\.locale,Locale(identifier:"zh_Hant_TW"))
    let renderer=ImageRenderer(content:content)
    renderer.scale=1
    guard let image=renderer.cgImage,image.width==Int(w),image.height==Int(h),
          let data=NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else{throw Trouble(code:"shape")}
    let suffix=largeReader ? (narrow ? "-320-larger":"-larger"):""
    let url=out.appending(path:"\(simple ? "u2-" : "")\(wide ? "mac":"phone")-\(name)\(suffix)-\(scheme == .light ? "light":"dark").png")
    try data.write(to:url,options:.atomic)
    print(url.lastPathComponent,data.count)
  }
  if CommandLine.arguments.contains("--received") {
    func capture(_ name:String) throws {
      if largeReader && name.hasPrefix("channel-"){return}
      for wide in [true,false] {
        for scheme in [ColorScheme.light,.dark] {
          try plate(NativePlate(d:d,ui:ui,wide:wide),name,wide,scheme)
        }
      }
    }
    let rows=d.rows, registry=d.register, file=folder.appending(path:"parley.json")
    let before=try Data(contentsOf:file)
    let ask=rows.last!.str("parent"), first=rows[rows.count-3].eventID, last=registry.reports[report]!
    precondition(ui.totals.isEmpty && !d.sending && d.batch==nil)
    ui.tabulate(plan,in:d)
    precondition(ui.received(last,at:rows.last!,in:d)=="本批已收到 3/3 份回覆")
    precondition(rows.dropLast().allSatisfy{row in
      guard let r=registry.reports[row.eventID] else{return true}
      return ui.received(r,at:row,in:d)==nil
    })
    try capture("received")
    d.register.mentions[ask]=nil
    precondition(ui.received(last,at:rows.last!,in:d)==nil)
    d.register=registry; d.register.reports[first]=nil
    precondition(ui.received(last,at:rows.last!,in:d)==nil)
    d.register=registry; d.line=last.member.id
    precondition(ui.received(last,at:rows.last!,in:d)==nil)
    d.line=nil; ui.clear()
    precondition(ui.totals.isEmpty && HomeState().received(last,at:rows.last!,in:Desk(folder:folder))==nil)
    // Simulate one missing receipt from the same approved 3-seat card, without another dispatch.
    d.rows.removeLast(); d.register.reports[report]=nil
    let second=d.rows.last!, receipt=d.register.reports[second.eventID]!
    ui.tabulate(plan,in:d)
    let partial="本批已收到 2/3 份回覆 · 其餘結果不明"
    precondition(ui.received(receipt,at:second,in:d)==partial)
    try capture("partial")
    d.rows=rows;d.register=registry
    ui.tabulate(plan,in:d)
    precondition(ui.received(receipt,at:second,in:d)==partial)
    for key in ["duplicate","batch","request","member","parent","protected","revision"] {
      ui=HomeState()
      d.rows=rows; d.register=registry
      var raw=try JSONSerialization.jsonObject(with:JSONEncoder().encode(last)) as! Object
      switch key {
      case "duplicate":d.register.reports[report]=receipt
      case "parent":d.rows[rows.count-1]["parent"]=UUID().uuidString
      case "member":raw[key]=try JSONSerialization.jsonObject(with:JSONEncoder().encode(receipt.member))
      case "protected":raw[key]=true
      default:raw[key]=UUID().uuidString
      }
      if key != "duplicate"{d.register.reports[report]=try JSONDecoder().decode(Receipt.self,from:sortedData(raw))}
      ui.tabulate(plan,in:d)
      precondition(ui.received(receipt,at:second,in:d)==partial,key)
    }
    d.rows=rows;d.register=registry;ui=HomeState()
    d.register.reports=[:];ui.tabulate(plan,in:d)
    precondition(ui.totals.isEmpty)
    d.register=registry
    let after=try Data(contentsOf:file)
    precondition(before==after && d.register.reports.count==3 && d.batch==nil && !d.sending)
    // Draft-only channel examples. Never submit or configure an external lane.
    let example=Room(project:"studio",title:"課間專題",id:"channel",name:"校園導航")
    var a=team.members[0], b=team.members[1]
    a.name="模擬.路線分析";b.name="模擬.體驗設計"
    guard d.select(example,team:Team(members:[a,b])) else{throw Trouble(code:"room")}
    ui.tabulate(plan,in:d)
    precondition(ui.totals.isEmpty && ui.received(last,at:rows.last!,in:d)==nil)
    var scratch=d.book
    _=try scratch.add("試走時同時記錄距離與轉彎次數。",kind:"decision")
    try d.commit(scratch)
    d.input="第一個路口要怎麼提示？"
    d.address(nil)
    let hint=MessageBar(d:d,ui:ui)
    precondition(MessageBar.channel(hint.addressed)=="本機模擬，不外送、不計費")
    try capture("channel-local")
    d.reset(); b.name="OpenAI.體驗設計"; b.engine = .openai
    try d.replaceTeam(Team(members:[a,b]))
    d.input="第一個路口要怎麼提示？"
    d.address(nil)
    precondition(hint.addressed?.map(\.id)==[a.id,b.id] && MessageBar.channel(hint.addressed).contains("API 閘道"))
    try capture("channel-mixed")
    d.reset();d.input="@未知 誰負責原型？"
    precondition(hint.addressed==nil)
    d.input="不點名，先存草稿。"
    precondition(hint.addressed==nil)
    d.input="@所有人 先看第一次試走"
    precondition(hint.addressed?.map(\.id)==[a.id,b.id])
    d.reset()
    ui.enter(d,example,b.id)
    d.privateInput="幫我列出第一次試走的觀察要點。"
    precondition(d.compartment != nil && d.member==b && MessageBar.channel([b]).contains("API 閘道"))
    try capture("channel-direct")
    precondition(!d.sending && d.batch==nil && d.register.reports.count==3)
    print("Receipt checks: same room/parent/batch/request/member/revision; duplicate, later, missing, protected, deletion, direct, clear, relaunch. Only the initial local mock run; no extra requests or storage updates from counting. Channel examples were not submitted.")
    return
  }
  if CommandLine.arguments.contains("--blind"){
    let old=try Fixture(.helperResult), receipt=d.register.reports[report]!
    d=old.d; ui=old.ui
    d.input="";d.replyIDs=[]
    let rows=d.rows, id=rows.last!.eventID
    guard let pair=d.comparison(rows.last!), pair.topic=="有什麼盲點？" else {throw Trouble(code:"pair")}
    let session=ReadingPair(room:d.book.room.roomKey,source:id,peer:pair.peer.eventID,reverse:true)
    let titles=["OpenAI","Anthropic"]
    for name in ["compare","blind-read","blind-reveal"]{
      if largeReader && name=="compare"{continue}
      session.shown = name=="blind-reveal"
      guard let read=session.resolve(d),zip(read.replies,titles).allSatisfy({$0.0.by.hasPrefix($0.1)}) else {throw Trouble(code:"reveal")}
      for wide in [false,true]{for scheme in [ColorScheme.light,.dark]{
        if name=="compare"{try plate(NativePlate(d:d,ui:ui,wide:wide),name,wide,scheme)}
        else {try plate(ReadingPanel(d:d,pair:session),name,wide,scheme,true)}
      }}
    }
    for row in rows where row.status != "review" {
      d.rows=rows.filter{$0.eventID != row.eventID}
      precondition(session.resolve(d)==nil)
    }
    d.rows=rows
    d.rows[rows.count-2]["body"]="助手：甲\n請獨立審查這個問題：不同題"
    precondition(session.resolve(d)==nil)
    d.rows=rows
    d.line=d.team.members.first!.id
    precondition(session.resolve(d)==nil)
    d.line=nil
    d.register.reports[pair.peer.eventID]=receipt
    precondition(session.resolve(d)==nil && d.batch==nil && !d.sending)
    print("Blind fixture: 2 authors, fixed order, missing replies, parents, quote, topic mismatch, direct and receipt excluded.")
    return
  }
  if CommandLine.arguments.contains("--tools"){
    let sample=try MacTools(URL.currentDirectory().appending(path:"target/debug/parley-group"))
    d=sample.d;ui=sample.ui
    try d.confirmProfiles()
    let good=d.profiles
    for wide in [true,false] {
      for scheme in [ColorScheme.light,.dark] {
        try plate(VStack(spacing:0){SheetTitle(name:"設定"){};Viewport{SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)}},"connections",wide,scheme,true)
      }
    }
    d.input="@"
    for scheme in [ColorScheme.light,.dark] {try plate(NativePlate(d:d,ui:ui,wide:true),"tools-mention",true,scheme)}
    d.reset()
    for name in ["tools","blocked"]{
      if name=="blocked"{d.profiles.edit(.claudeB,folder:true,path:good.home[.claudeA]!)}
      for scheme in [ColorScheme.light,.dark]{
        try plate(VStack(spacing:0){SheetTitle(name:"連接模型 · 本機工具與雙分身"){};ProfileEditor(d:d)},name,true,scheme,true)
      }
    }
    d.profiles=good
    let code=try sample.patch(),editor=ToolForm()
    editor.path=sample.repo.path;editor.selected=code;editor.held=d.ticket
    for scheme in [ColorScheme.light,.dark]{
      try plate(PatchPanel(d:d,ui:ui,form:editor),"changes",true,scheme,true)
    }
    let pair=try sample.ready(code)
    for scheme in [ColorScheme.light,.dark]{
      try plate(NativePlate(d:d,ui:ui,wide:true),"attached",true,scheme)
      try plate(BatchPane(d:d,batch:pair),"code-review",true,scheme,true)
    }
    await d.dispatch(pair)
    guard d.register.reports.count==2, d.message==nil else{throw Trouble(code:"no_results")}
    for scheme in [ColorScheme.light,.dark]{
      try plate(NativePlate(d:d,ui:ui,wide:true),"code-results",true,scheme)
    }
    let offline=try sample.gateway()
    for wide in [true,false]{for scheme in [ColorScheme.light,.dark]{try plate(BatchPane(d:d,batch:offline),"gateway",wide,scheme,true)}}
    return
  }
  let reflect=CommandLine.arguments.contains("--reflect")
  let dot=CommandLine.arguments.contains("--dot-handoff")
  if reflect || dot || CommandLine.arguments.contains("--lines"){
    let space=Room(project:"studio",title:"課間專題",id:"private",name:"校園導航")
    var a=team.members[0],b=team.members[1]
    a.name="模擬.演算法分析";a.duty="比較步行距離與轉彎次數。"
    b.name="模擬.體驗設計";b.duty="找出初次使用的困惑。"
    guard d.select(space,team:Team(members:[a,b])) else {throw Trouble(code:"storage")}
    var shared=d.book
    let last=try shared.add("只推薦最短路線",kind:"decision")
    _=try shared.add("過多轉彎會增加辨認負擔。",kind:"dissent",author:"小林",refs:[last])
    _=try shared.add("並列最短與少轉彎兩條路",kind:"decision",old:[last])
    try d.commit(shared)
    ui.enter(d,space,b.id)
    try d.keepNote(d.compartment!.key,text:"現場先問：第一個路口往哪走？")
    ui.enter(d,space,a.id)
    if dot {
      let key=d.compartment!.key, editor=PocketEditor()
      let raw = "試走時，分開記錄轉彎次數與多走的距離。"
      for name in ["dot-line","dot-input","dot-preview","dot-saved"]{
        if name=="dot-input"{editor.text=raw}
        if name=="dot-saved"{try d.confirmDot(d.previewDot(key,raw:raw),raw:raw);editor.text=""}
        for wide in [false,true] {for scheme in [ColorScheme.light,.dark] {
          if name=="dot-preview"{try d.previewDot(key,raw:raw)}
          if name=="dot-line" {try plate(NativePlate(d:d,ui:ui,wide:wide),name,wide,scheme)}
          else {try plate(DotPanel(d:d,key:key,editor:editor),name,wide,scheme,true)}
        }}
      }
      return
    }
    try d.keepNote(d.compartment!.key,text:"比較多走 30 公尺能否少轉兩次。")
    d.privateInput="幫我列出試走要量的指標。"
    d.submit()
    guard let line=d.batch else{throw Trouble(code:"no_line")}
    await d.dispatch(line)
    guard let visible=d.compartment,visible.posts.count==2 else{throw Trouble(code:"no_private_reply")}
    if reflect {
      ui.visit(d,space)
      d.input="兩條路要怎麼比較？"
      d.address(nil); d.submit()
      guard let pair=d.batch else{throw Trouble(code:"no_pair")}
      await d.dispatch(pair)
      ui.enter(d,space,a.id)
      guard let note=visible.notes.first else{throw Trouble(code:"no_note")}
      for draft in d.compartment!.notes where !draft.kept {try d.reviseNote(visible.key,id:draft.id,keep:false)}
      let links=d.history(visible.key,noteID:note.id)
      guard links.map({$0.id})==[pair.id,line.id], d.reviewed(visible.key,noteID:note.id,batch:pair.id)?.response != nil else{throw Trouble(code:"no_trace")}
      for wide in [false,true] {
        for scheme in [ColorScheme.light,.dark] {
          for name in ["backlinks","history","readback"]{
            let editor=PocketEditor()
            editor.opened=name=="backlinks" ? nil:note.id; editor.selected=name=="readback" ? pair.id:nil
            let panel=PocketPanel(d:d,ui:ui,seat:a,key:visible.key,editor:editor)
            try plate(panel,name,wide,scheme,true)
          }
        }
      }
      return
    }
    for wide in [false,true] {
      for scheme in [ColorScheme.light,.dark] {
        try plate(NativePlate(d:d,ui:ui,wide:wide),"direct",wide,scheme)
        try plate(PocketPanel(d:d,ui:ui,seat:a,key:visible.key),"pocket",wide,scheme,true)
      }
    }
    ui.visit(d,space)
    d.input="這兩種走法，該怎麼公平比較？"
    d.address(nil);d.submit()
    guard let paired=d.batch,paired.lanes.count==2 else{throw Trouble(code:"no_pair")}
    for wide in [false,true] {
      for scheme in [ColorScheme.light,.dark] {try plate(BatchPane(d:d,batch:paired),"paired",wide,scheme,true)}
    }
    await d.dispatch(paired)
    for wide in [false,true] {
      for scheme in [ColorScheme.light,.dark] {
        try plate(NativePlate(d:d,ui:ui,wide:wide),"opinions",wide,scheme)
        if !wide {try plate(VStack(spacing:0){SheetTitle(name:"議室"){};Viewport{RoomIndex(d:d,ui:ui)}},"lines",wide,scheme)}
      }
    }
    return
  }
  for wide in [false,true] {
    for scheme in [ColorScheme.light,.dark] {
      d.reset()
      d.focus=nil
      try plate(NativePlate(d:d,ui:ui,wide:wide),"room",wide,scheme)
      try plate(NativePlate(d:d,ui:ui,wide:wide,seats:true),"seats",wide,scheme)
      d.input="@"
      try plate(NativePlate(d:d,ui:ui,wide:wide),"mention",wide,scheme)
      d.reset()
      d.input="這輪請各自提出一個盲點。"
      d.address(nil)
      d.submit()
      guard let preview=d.batch else {throw Trouble(code:"preview")}
      try plate(BatchPane(d:d,batch:preview),"review",wide,scheme,true)
      d.reset()
      try plate(AuditPane(d:d,ui:ui,id:report),"audit",wide,scheme,true)
      if wide {
        try plate(NativePlate(d:d,ui:ui,wide:true,memory:true),"memory",wide,scheme)
      } else { try plate(MemoryPane(d:d,ui:ui,desktopPreview:false),"memory",wide,scheme) }
      try plate(create,"create",wide,scheme,true)
      ui.editing=true
      form.edit=team.members.first?.id
      try plate(create,"avatars",wide,scheme,true)
      var model = team.members[0]
      try plate(AvatarWorkshop(member:.constant(model),form:form,sample:Glance()),"studio",wide,scheme,true)
      model.look=AvatarSpec(shape:5,palette:0,eyes:0,accessory:2)
      let blink=Glance.blink(0,seed:1.2)
      for (stage,time) in [("idle",0.3),("blink",blink+0.06),("thinking",0.068)] {
        let pose=Glance.at(time,seed:1.2,thinking:stage=="thinking")
        try plate(AvatarWorkshop(member:.constant(model),form:form,sample:pose),stage,wide,scheme,true)
      }
      ui.editing=false
      form.edit=nil
      let settings=VStack(spacing:0){SheetTitle(name:"設定"){};Viewport{SettingsIndex(clear:{},sending:false,desk:d,desktopPreview:wide)}}
      try plate(settings,"settings",wide,scheme,true)
      let privacy=VStack(spacing:0){SheetTitle(name:Policy.privacy.rawValue){};Viewport{PolicyBody(page:.privacy)}}
      try plate(privacy,"privacy",wide,scheme,true)
    }
  }
  d.reset()
  team.leader=team.members[2].id
  try d.replaceTeam(team)
  d.input="週一上線，如何分工？"
  d.submit()
  guard let first=d.batch else{throw Trouble(code:"host")}
  await d.dispatch(first)
  let source=d.rows.last!.eventID
  d.relay(.recommendation(source))
  guard let hand=d.batch, hand.lanes.count==2 else{throw Trouble(code:"no_handoff")}
  for wide in [false,true] {
    for scheme in [ColorScheme.light,.dark] {try plate(BatchPane(d:d,batch:hand),"relay",wide,scheme,true)}
  }
  await d.dispatch(hand)
  guard let a=d.rows.last(where:{d.register.reports[$0.eventID]?.member.id == team.members[0].id}) else {throw Trouble(code:"author")}
  d.relay(.respond(a.eventID,[team.members[1].id]))
  guard let counter=d.batch else{throw Trouble(code:"reply")}
  await d.dispatch(counter)
  let b=d.rows.last!.eventID
  d.relay(.respond(b,[team.members[2].id]))
  guard let close=d.batch else{throw Trouble(code:"host")}
  await d.dispatch(close)
  guard d.register.reports[d.rows.last!.eventID]?.forwarded == [b],d.register.reports[b]?.forwarded == [a.eventID] else{throw Trouble(code:"link")}
  d.focus=nil
  for wide in [false,true] {
    for scheme in [ColorScheme.light,.dark] {try plate(NativePlate(d:d,ui:ui,wide:wide),"crosstalk",wide,scheme)}
  }
}
