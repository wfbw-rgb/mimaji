import SwiftUI
import UIKit

extension Dictionary where Key==String, Value==Any {
 func str(_ k:String)->String{self[k] as? String ?? ""}
 var title:String{[str("platform"),str("name"),str("user"),"未命名"].first{!$0.isEmpty}!}
 var deleted:Bool{(self["trash"] as? NSNumber)?.int64Value ?? 0 > 0}
}
extension Vault {
 var entries:[Row]{data?["rows"] as? [Row] ?? []}
 func write(_ row:Row,_ tag:String,done:@escaping ()->Void){
  perform{
   guard var obj=self.data else{return}
   var rows=self.entries
   if let i=rows.firstIndex(where:{$0.str("uid")==row.str("uid")}){rows[i]=row}else{rows.insert(row,at:0)}
   obj["rows"]=rows
   try await self.save(obj,base:tag)
   done()
  }
 }
}
struct Draft:Identifiable{
 let id=UUID()
 var row:Row
 let tag:String
}
func fresh(_ kind:String="登录账号")->Row{["uid":UUID().uuidString,"kind":kind,"trash":0]}
func stamp()->Int64{Int64(Date().timeIntervalSince1970*1000)}
func randomPass(_ count:Int)->String{
 let chars=Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%&*-_")
 return String((0..<count).map{_ in chars.randomElement()!})
}
struct NativeLibrary:View {
 @EnvironmentObject var v:Vault
 @State private var tab=0
 @State private var filter="全部"
 @State private var query=""
 @State private var draft:Draft?
 @State private var shown=false
 @State private var copied=false
 @State private var generated=randomPass(20)
 @State private var count=20
 @State private var label=""
 @State private var last=Date()
 @AppStorage("quick") var quick=false
 var tag:String{v.snapshot?.tag ?? ""}
 var rows:[Row]{v.entries.filter{r in
  guard r.deleted == (filter=="回收站" && tab==0) else{return false}
  if tab==1{return !r.str("totp").isEmpty}
  if tab==2{return r.str("kind")=="生成的密码"}
  if !["全部","回收站"].contains(filter) && !(filter=="收藏" && r["fav"] as? Bool==true) && r.str("group") != filter{return false}
  return query.isEmpty || ["platform","name","link","user","group","tags"].contains{r.str($0).localizedCaseInsensitiveContains(query)}
 }}
 func copy(_ s:String){
  UIPasteboard.general.setItems([["public.utf8-plain-text":s]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(45)])
  copied=true
  DispatchQueue.main.asyncAfter(deadline:.now()+1.4){copied=false}
 }
 func records(_ items:[Row])->some View{
  ForEach(items,id:\.identity){r in
   NavigationLink(destination:detail(r.identity)){
    HStack(spacing:13){
     Text(String(r.title.prefix(1))).font(.headline).foregroundStyle(.white).frame(width:40,height:40).background(Color.blue.gradient,in:RoundedRectangle(cornerRadius:13))
     VStack(alignment:.leading,spacing:4){
      Text(r.title).font(.headline).lineLimit(1)
      if tab==1{CodeView(source:r.str("totp"),copy:copy)}
      else{Text(r.str("user").isEmpty ? r.str("name"):r.str("user")).foregroundStyle(.secondary).font(.subheadline).lineLimit(1)}
     }
     Spacer()
     if r["fav"] as? Bool==true{Image(systemName:"star.fill").foregroundColor(.orange)}
    }.padding(.vertical,4)
   }.swipeActions{
    Button(r.deleted ? "恢复":"移入回收站"){trash(r)}.tint(r.deleted ? .green:.red).disabled(!v.online)
   }.contextMenu{Button("复制密码"){copy(r.str("pass"))};Button("复制账号"){copy(r.str("user"))}}
  }
 }
 func trash(_ entry:Row){var r=entry;r["trash"]=r.deleted ? 0:stamp();r["changed"]=stamp();v.write(r,tag){}}
 func detail(_ id:String)->some View{
  List{
   if let r=v.entries.first(where:{$0.identity==id}){
    Section(r.title){
     ForEach(["name","user","pass","group","link","note","expires","tags","state"],id:\.self){k in
      if !r.str(k).isEmpty{field(names[k] ?? k,r.str(k),k=="pass")}
     }
     if let url=URL(string:r.str("link")),["https","http"].contains(url.scheme),url.host != nil{Link("打开网站",destination:url)}
     if !r.str("totp").isEmpty{CodeView(source:r.str("totp"),copy:copy)}
    }
    ForEach(["fields","refs","history"],id:\.self){key in
     let extra=r[key] as? [Row] ?? []
     ForEach(extra.indices,id:\.self){i in field(extra[i].str("name"),extra[i].str("value"),true)}
    }
    Section{
     Button("编辑"){draft=Draft(row:r,tag:tag)}
     Button(r["fav"] as? Bool==true ? "取消收藏":"加入收藏"){var a=r;a["fav"]=r["fav"] as? Bool != true;a["changed"]=stamp();v.write(a,tag){}}
     Button(r.deleted ? "恢复":"移入回收站"){trash(r)}
    }.disabled(!v.online || v.busy)
   }
  }.navigationTitle("账号详情").toolbar{eye}
 }
 func field(_ title:String,_ value:String,_ secret:Bool)->some View{
  Button{copy(value)}label:{HStack{VStack(alignment:.leading){Text(title).font(.caption).foregroundStyle(.secondary);Text(secret && !shown ? "••••••••":value).foregroundStyle(.primary)};Spacer();Image(systemName:"doc.on.doc")}}.buttonStyle(.plain)
 }
 var eye:some View{Button{shown.toggle()}label:{Image(systemName:shown ? "eye":"eye.slash")}.accessibilityLabel("切换密码显示")}
 var home:some View{
  NavigationStack{
   List{
    ScrollView(.horizontal,showsIndicators:false){
     HStack{
      ForEach(["全部","收藏","回收站"]+Array(Set(v.entries.map{$0.str("group")}.filter{!$0.isEmpty && !["全部","收藏","回收站"].contains($0)})).sorted(),id:\.self){g in
       Button(g){filter=g}.buttonStyle(.borderedProminent).tint(filter==g ? Color.blue:Color.secondary.opacity(0.46)).buttonBorderShape(.capsule)
      }
     }
    }.listRowBackground(Color.clear).listRowInsets(EdgeInsets())
    if rows.isEmpty{Text("暂无匹配记录").foregroundStyle(.secondary)}
    records(rows)
   }.searchable(text:$query,prompt:"搜索账号、名称或网站").navigationTitle("密码集")
    .refreshable{v.perform{try await v.load()}}
    .toolbar{eye;Button{draft=Draft(row:fresh(),tag:tag)}label:{Image(systemName:"plus.circle.fill")}.disabled(!v.online)}
  }
 }
 var generator:some View{
  NavigationStack{
   Form{
    Section{
     Text(shown ? generated:"•••• •••• •••• ••••").font(.title2.monospaced()).foregroundColor(.blue)
     Stepper("长度  \(count)",value:$count,in:12...64).onChange(of:count){generated=randomPass($0)}
     Button("重新生成"){generated=randomPass(count)}
     Button("复制密码"){copy(generated)}
    }
    Section{
     TextField("记录名称（可选）",text:$label).submitLabel(.done)
     Button("保存记录"){
      var r=fresh("生成的密码");r["platform"]=label.isEmpty ? "随机密码":label;r["pass"]=generated;r["changed"]=stamp()
      v.write(r,tag){label="";generated=randomPass(count)}
     }.disabled(!v.online || v.busy)
    }
    Section("已保存"){records(rows)}
   }.navigationTitle("生成器").toolbar{eye}
  }
 }
 var settings:some View{
  NavigationStack{
   Form{
    Section("同步"){Text(v.host);Button("立即同步"){v.perform{try await v.load()}}}
    Section("安全"){
     Button(quick ? "关闭生物识别":"启用面容或指纹"){if quick{Quick.forget()}else{v.perform{try v.enable()}}}
     Button("立即锁定",role:.destructive){v.lock()}
    }
    Text("密码集 2.0.0 · SwiftUI").foregroundStyle(.secondary)
   }.navigationTitle("我的")
  }
 }
 var body:some View{
  TabView(selection:$tab){
   home.tabItem{Label("密码",systemImage:"key.fill")}.tag(0)
   NavigationStack{List{records(rows)}.navigationTitle("验证码")}.tabItem{Label("验证码",systemImage:"timer")}.tag(1)
   generator.tabItem{Label("生成器",systemImage:"dice")}.tag(2)
   settings.tabItem{Label("我的",systemImage:"person.crop.circle")}.tag(3)
  }.sheet(item:$draft){d in Editor(d:d)}
   .safeAreaInset(edge:.top){if !v.message.isEmpty || !v.online || copied || v.busy{Text(copied ? "已复制":(!v.message.isEmpty ? v.message:(v.busy ? "同步中…":"离线只读"))).font(.footnote).padding(7).background(.regularMaterial,in:Capsule())}}
   .simultaneousGesture(DragGesture(minimumDistance:0).onChanged{_ in last=Date()})
   .task{while !Task.isCancelled{
    try? await Task.sleep(nanoseconds:12_000_000_000)
    if Task.isCancelled{return}
    if Date().timeIntervalSince(last)>Double(v.data?["timeout"] as? Int ?? 5)*60{v.lock();return}
    if draft==nil && !v.busy && v.online{v.perform{try await v.load()}}
   }}
 }
}
extension Dictionary where Key==String,Value==Any{var identity:String{str("uid")}}
let names=["platform":"平台","name":"名称","user":"账号","pass":"密码","link":"网址","group":"分组","totp":"验证码密钥","note":"备注","expires":"到期时间","tags":"标签","state":"状态"]
struct Editor:View{
 @EnvironmentObject var v:Vault
 @Environment(\.dismiss) var close
 @State var d:Draft
 @State var visible=false
 var body:some View{
  NavigationStack{
   Form{
    ForEach(["platform","name","user","pass","link","group","totp","note","tags"],id:\.self){k in
     let text=Binding<String>(get:{d.row.str(k)},set:{d.row[k]=$0})
     VStack(alignment:.leading){Text(names[k]!).font(.caption).foregroundStyle(.secondary)
      if (k=="pass" || k=="totp") && !visible{SecureField(names[k]!,text:text)}
      else{TextField(names[k]!,text:text,axis:.vertical).textInputAutocapitalization(.never).autocorrectionDisabled()}
     }
    }
    Toggle("显示密码和密钥",isOn:$visible)
    Button("生成随机密码"){d.row["pass"]=randomPass(20)}
    Menu("选择已有分组"){ForEach(Array(Set(v.entries.map{$0.str("group")}.filter{!$0.isEmpty})).sorted(),id:\.self){g in Button(g){d.row["group"]=g}}}
    if !v.message.isEmpty{Text(v.message).foregroundColor(.red)}
   }.navigationTitle("编辑记录").toolbar{
    ToolbarItem(placement:.cancellationAction){Button("取消"){close()}}
    ToolbarItem(placement:.confirmationAction){Button("保存"){
     var row=d.row;row["changed"]=stamp()
     if let old=v.entries.first(where:{$0.identity==row.identity})?.str("pass"),!old.isEmpty,old != row.str("pass"){
      row["history"]=[["name":"历史密码","value":old,"secret":true] as Row]+(row["history"] as? [Row] ?? [])
     }
     v.write(row,d.tag){close()}
    }.disabled(v.busy || !v.online || d.row.title=="未命名")}
   }
  }.interactiveDismissDisabled()
 }
}
