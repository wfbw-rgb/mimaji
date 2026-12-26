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
func randomPass(_ count:Int,_ symbols:Bool=true)->String{
 let chars=Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"+(symbols ? "!@#$%&*-_":""))
 return String((0..<count).map{_ in chars.randomElement()!})
}

private let blue=Color(red:0.13,green:0.39,blue:0.95)
private let royal=LinearGradient(colors:[Color(red:0.22,green:0.63,blue:1),blue,.indigo],startPoint:.topLeading,endPoint:.bottomTrailing)
struct Sky:View {
 @Environment(\.colorScheme) var theme
 var body:some View{
  let dark=theme == .dark
  ZStack{
   Color(uiColor:.systemGroupedBackground)
   LinearGradient(colors:dark ? [Color.indigo.opacity(0.29),Color.cyan.opacity(0.05),.clear]:[Color(red:0.85,green:0.92,blue:1),Color(red:0.94,green:0.96,blue:1),Color(red:0.95,green:0.96,blue:0.99)],startPoint:.top,endPoint:.bottom)
   RadialGradient(colors:[Color.cyan.opacity(0.14),.clear],center:.topLeading,startRadius:0,endRadius:300)
   RadialGradient(colors:[Color.indigo.opacity(0.14),.clear],center:.topTrailing,startRadius:0,endRadius:320)
  }.ignoresSafeArea()
 }
}
extension View{
 func panel(_ radius:CGFloat=23)->some View{
  background(Color(uiColor:.secondarySystemGroupedBackground).opacity(0.90),in:RoundedRectangle(cornerRadius:radius,style:.continuous))
   .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).stroke(Color.white.opacity(0.23),lineWidth:1).allowsHitTesting(false))
   .shadow(color:.indigo.opacity(0.045),radius:9,y:4)
 }
 func insetPage()->some View{
  padding(.horizontal,18).padding(.top,12).padding(.bottom,32).frame(maxWidth:650).frame(maxWidth:.infinity)
 }
}
struct Waves:View{
 var body:some View{
  GeometryReader{g in
   ZStack{
    royal
    ForEach(0..<4,id:\.self){i in
     Circle().stroke(.white.opacity(0.16),lineWidth:1).frame(width:CGFloat(125+i*48)).position(x:g.size.width*0.94,y:g.size.height*0.03)
    }
    Circle().fill(.white.opacity(0.07)).frame(width:290).position(x:50,y:g.size.height+115)
   }.frame(width:g.size.width,height:g.size.height).clipped()
  }.allowsHitTesting(false)
 }
}
struct Jewel:View{
 var size:CGFloat=80
 var body:some View{
  Image(systemName:"key.fill").font(.system(size:size*0.49,weight:.medium)).rotationEffect(.degrees(45)).foregroundColor(.white).frame(width:size,height:size)
   .background(royal).overlay(Circle().fill(.white.opacity(0.15)).frame(width:size*1.45).offset(x:-size*0.32,y:-size*0.78))
   .clipShape(RoundedRectangle(cornerRadius:size*0.275,style:.continuous))
   .overlay(RoundedRectangle(cornerRadius:size*0.275,style:.continuous).stroke(.white.opacity(0.5)))
   .shadow(color:blue.opacity(0.24),radius:size/6,y:size/10)
 }
}
private enum Marks{
 static let raw:[String:[String]]={
  guard let url=Bundle.main.url(forResource:"marks",withExtension:"json"),let bytes=try? Data(contentsOf:url) else{return [:]}
  return (try? JSONDecoder().decode([String:[String]].self,from:bytes)) ?? [:]
 }()
 static let aliases:[(String,String)]=raw.flatMap{id,data in data[0].split(separator:"|").map{(String($0),id)}}.sorted{$0.0.count>$1.0.count}
 static let cache=NSCache<NSString,UIImage>()
 static func icon(_ r:Row)->UIImage?{
  let t=r.title.lowercased(),url=r.str("link").lowercased()
  let name=r.str("icon")
  let id=raw[name] != nil ? name : aliases.first{a,_ in t==a || (a.count>=2 && (t.hasPrefix(a) || url.contains("."+a+".") || url.contains("//"+a+".") || (a.contains(".") && url.contains(a))))}?.1 ?? ""
  if let img=cache.object(forKey:id as NSString){return img}
  guard let val=raw[id],let bytes=Data(base64Encoded:val[1]),let img=UIImage(data:bytes) else{return nil}
  cache.setObject(img,forKey:id as NSString);return img
 }
}
struct Mark:View{
 let row:Row
 var size:CGFloat=44
 var body:some View{
  let colors:[Color]=[.indigo,.teal,.blue,.purple,.orange,.pink]
  let idx=Int(row.title.unicodeScalars.first?.value ?? 0)%colors.count
  Group{
   if let img=Marks.icon(row){Image(uiImage:img).resizable()}
   else if row.str("kind")=="生成的密码"{Image(systemName:"dice.fill").font(.title2).foregroundColor(.white).frame(width:size,height:size).background(royal)}
   else{Text(String(row.title.prefix(1)).uppercased()).font(.system(size:size*0.45,weight:.semibold,design:.rounded)).foregroundColor(.white).frame(width:size,height:size).background(colors[idx].gradient)}
  }.frame(width:size,height:size).clipShape(RoundedRectangle(cornerRadius:size*0.31,style:.continuous)).shadow(color:.black.opacity(0.08),radius:3,y:2)
 }
}
struct SymbolTile:View{
 let name:String
 var color:Color=blue
 var body:some View{Image(systemName:name).font(.system(size:16,weight:.medium)).foregroundColor(.white).frame(width:32,height:32).background(color.gradient,in:RoundedRectangle(cornerRadius:10))}
}
struct Placeholder:View{
 let icon:String
 let title:String
 let hint:String
 var body:some View{
  VStack(spacing:11){
   Image(systemName:icon).font(.system(size:30,weight:.medium)).frame(width:66,height:66).background(.blue.opacity(0.09),in:Circle()).foregroundColor(.blue)
   Text(title).font(.headline)
   Text(hint).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
  }.padding(28).frame(maxWidth:.infinity)
 }
}
struct CodeTile:View{
 let row:Row
 let copy:(String)->Void
 var body:some View{
  TimelineView(.periodic(from:.now,by:1)){tick in
   if let (code,left)=CodeView.code(row.str("totp"),tick.date){
    let period=Int(URLComponents(string:row.str("totp"))?.queryItems?.first{$0.name=="period"}?.value ?? "") ?? 30
    Button{copy(code)}label:{
     HStack{
      Text(String(code.prefix(code.count/2))+" "+String(code.suffix(code.count-code.count/2))).font(.system(size:30,weight:.semibold,design:.rounded)).monospacedDigit().tracking(1).minimumScaleFactor(0.65)
      Spacer()
      ZStack{
       Circle().stroke(.blue.opacity(0.12),lineWidth:3)
       Circle().trim(from:0,to:CGFloat(left)/CGFloat(max(1,period))).stroke(style:StrokeStyle(lineWidth:3,lineCap:.round)).rotationEffect(.degrees(-90))
       Text("\(left)").font(.caption.bold()).monospacedDigit()
      }.frame(width:34,height:34)
     }.foregroundColor(left<=5 ? .orange:.blue)
    }.buttonStyle(.plain)
   }else{Text("请检查验证码密钥").font(.caption).foregroundStyle(.secondary)}
  }
 }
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
  UISelectionFeedbackGenerator().selectionChanged();copied=true
  DispatchQueue.main.asyncAfter(deadline:.now()+1.4){copied=false}
 }

 @State private var path=[String]()

 @State private var keyboard=false
 @State private var symbols=true
 @State private var sort=false
 @AppStorage("serverName") var serverName="我的 NAS"
 var groups:[String]{Array(Set(v.entries.map{$0.str("group")}.filter{!$0.isEmpty && !["全部","收藏","回收站"].contains($0)})).sorted()}
 var visibleGroups:[String]{["全部","收藏"] + (filter=="回收站" ? ["回收站"]:[]) + groups}
 var results:[Row]{sort ? rows.sorted{$0.title.localizedStandardCompare($1.title) == .orderedAscending}:rows}
 var eye:some View{
  Button{shown.toggle()}label:{Image(systemName:shown ? "eye":"eye.slash").frame(width:44,height:44)}.accessibilityLabel("切换密码显示")
 }
 func header(_ name:String)->some View{
  HStack(spacing:6){
   Text(name).font(.system(size:31,weight:.bold)).tracking(-0.8).lineLimit(1).minimumScaleFactor(0.76)
   Spacer()
   if tab==0{
    Menu{
     Button{sort.toggle()}label:{Label(sort ? "恢复原顺序":"按名称排序",systemImage:"arrow.up.arrow.down")}
     Button{filter="回收站";query=""}label:{Label("回收站",systemImage:"trash")}
     Button{v.perform{try await v.load()}}label:{Label("立即同步",systemImage:"arrow.triangle.2.circlepath")}
     Button{v.lock()}label:{Label("锁定",systemImage:"lock")}
    }label:{Image(systemName:"ellipsis").font(.headline).frame(width:44,height:44).background(.regularMaterial,in:Circle())}
    Button{draft=Draft(row:fresh(),tag:tag)}label:{Image(systemName:"plus").font(.title3.bold()).foregroundColor(.white).frame(width:44,height:44).background(royal,in:Circle()).shadow(color:blue.opacity(0.22),radius:7,y:4)}.disabled(!v.online).accessibilityLabel("新建密码")
   }else if tab==2{eye.background(.regularMaterial,in:Circle())}
   else if tab==3{Button{v.perform{try await v.load()}}label:{Image(systemName:"arrow.clockwise").frame(width:44,height:44).background(.regularMaterial,in:Circle())}.accessibilityLabel("同步").disabled(v.busy)}
   else{Button{v.lock()}label:{Image(systemName:"lock").frame(width:44,height:44).background(.regularMaterial,in:Circle())}.accessibilityLabel("锁定")}
  }.foregroundStyle(.primary)
 }
 func rowView(_ r:Row)->some View{
  HStack(spacing:0){
   Button{path.append(r.identity)}label:{
    HStack(spacing:13){
     Mark(row:r)
     VStack(alignment:.leading,spacing:4){
      HStack(spacing:5){
       Text(r.title).font(.system(size:17,weight:.semibold)).lineLimit(1)
       if r["fav"] as? Bool==true{Image(systemName:"star.fill").font(.caption2).foregroundColor(.orange)}
      }
      let sub=[r.str("user"),r.str("name"),r.str("group"),r.str("kind")].first{!$0.isEmpty && $0 != r.title} ?? ""
      if !sub.isEmpty{Text(sub).foregroundStyle(.secondary).font(.system(size:14)).lineLimit(1)}
     }
     Spacer(minLength:2)
    }.frame(minHeight:72).contentShape(Rectangle())
   }.buttonStyle(.plain)
   if tab==1 || r.str("pass").isEmpty{
    Button{path.append(r.identity)}label:{Image(systemName:"chevron.right").font(.footnote.bold()).frame(width:44,height:44)}.foregroundStyle(.secondary)
   }else{
    Button{copy(r.str("pass"))}label:{Image(systemName:"doc.on.doc").font(.system(size:18)).foregroundStyle(.secondary).frame(width:44,height:44)}.accessibilityLabel("复制密码")
   }
  }.padding(.leading,15).padding(.trailing,6)
   .contextMenu{
    if !r.str("pass").isEmpty{Button("复制密码"){copy(r.str("pass"))}}
    if !r.str("user").isEmpty{Button("复制账号"){copy(r.str("user"))}}
    Button("编辑"){draft=Draft(row:r,tag:tag)}.disabled(!v.online)
    Button(r.deleted ? "恢复":"移入回收站"){trash(r)}.disabled(!v.online)
   }
 }
 func records(_ items:[Row])->some View{
  LazyVStack(spacing:0){
   ForEach(items,id:\.identity){r in
    rowView(r)
    if r.identity != items.last?.identity{Divider().padding(.leading,72)}
   }
  }.panel()
 }
 func trash(_ entry:Row){var r=entry;r["trash"]=r.deleted ? 0:stamp();r["changed"]=stamp();v.write(r,tag){path=[]}}
 func field(_ title:String,_ value:String,_ secret:Bool)->some View{
  Button{copy(value)}label:{
   HStack{VStack(alignment:.leading,spacing:6){
    Text(title).font(.caption).foregroundStyle(.secondary)
    Text(secret && !shown ? "••••••••••••":value).font(secret ? .body.monospaced():.body).multilineTextAlignment(.leading)
   };Spacer();Image(systemName:"doc.on.doc").foregroundStyle(.secondary)}
   .padding(16).contentShape(Rectangle())
  }.buttonStyle(.plain)
 }
 @ViewBuilder func detail(_ id:String)->some View{
  if let r=v.entries.first(where:{$0.identity==id}){
   ScrollView{
    VStack(spacing:18){
     Mark(row:r,size:72)
     Text(r.title).font(.title2.bold()).multilineTextAlignment(.center)
     HStack(spacing:14){
      Button{var a=r;a["fav"]=r["fav"] as? Bool != true;a["changed"]=stamp();v.write(a,tag){}}label:{Image(systemName:r["fav"] as? Bool==true ? "star.fill":"star").foregroundColor(.orange).frame(width:46,height:46).panel(24)}.disabled(!v.online)
      eye.panel(24)
      if let url=URL(string:r.str("link")),["https","http"].contains(url.scheme),url.host != nil,url.user==nil{Link(destination:url){Image(systemName:"arrow.up.right").frame(width:46,height:46).panel(24)}}
     }
     VStack(spacing:0){
      let keys=["user","pass","name","group","link","note","expires","tags","state"].filter{!r.str($0).isEmpty}
      ForEach(keys,id:\.self){k in
       field(names[k] ?? k,r.str(k),k=="pass")
       if k != keys.last{Divider().padding(.leading,16)}
      }
     }.panel()
     if !r.str("totp").isEmpty{CodeTile(row:r,copy:copy).padding().panel()}
     ForEach(["fields","refs","history"],id:\.self){key in
      let extra=r[key] as? [Row] ?? []
      if !extra.isEmpty{
       VStack(spacing:0){ForEach(extra.indices,id:\.self){i in field(extra[i].str("name"),extra[i].str("value"),true)}}.panel()
      }
     }
     Button{trash(r)}label:{Label(r.deleted ? "恢复记录":"移入回收站",systemImage:r.deleted ? "arrow.uturn.backward":"trash").frame(maxWidth:.infinity,minHeight:50)}.foregroundColor(r.deleted ? .blue:.red).panel().disabled(!v.online)
    }.insetPage()
   }.background(Sky()).navigationTitle("账号详情").navigationBarTitleDisplayMode(.inline)
    .toolbar{Button("编辑"){draft=Draft(row:r,tag:tag)}.disabled(!v.online)}
    .onDisappear{shown=false}
  }
 }
 var home:some View{
  VStack(spacing:15){
   header("密码集")
   HStack(spacing:9){
    Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
    TextField("搜索账号、名称或网站",text:$query).autocorrectionDisabled().textInputAutocapitalization(.never)
    if !query.isEmpty{Button{query=""}label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)}}
   }.padding(.horizontal,15).frame(height:47).panel(17)
   ScrollView(.horizontal,showsIndicators:false){
    HStack(spacing:8){
     ForEach(visibleGroups,id:\.self){g in
      Button{filter=g}label:{
       HStack(spacing:5){
        if g=="收藏"{Image(systemName:"star").font(.caption)}
        if g=="回收站"{Image(systemName:"trash").font(.caption)}
        Text(g)
       }.font(.subheadline.weight(.medium)).foregroundColor(filter==g ? .white:.primary).padding(.horizontal,16).frame(height:36)
        .background(filter==g ? blue:Color(uiColor:.secondarySystemGroupedBackground).opacity(0.82),in:Capsule())
      }
     }
    }
   }
   let items=results
   if items.isEmpty{Placeholder(icon:"magnifyingglass",title:"暂无记录",hint:query.isEmpty ? "点右上角加号创建一条记录":"试试其他名称或账号")}
   else{records(items)}
  }
 }
 var codes:some View{
  LazyVStack(spacing:14){
   header("验证码")
   if rows.isEmpty{Placeholder(icon:"timer",title:"暂无验证码",hint:"在账号编辑页添加验证码密钥，就能在这里查看动态口令。")}
   ForEach(rows,id:\.identity){r in
    VStack(spacing:0){
     rowView(r)
     Divider().padding(.horizontal,16)
     CodeTile(row:r,copy:copy).padding(17)
    }.panel()
   }
  }
 }
 func roll(){generated=randomPass(count,symbols)}
 var generator:some View{
  VStack(spacing:16){
   header("密码生成器")
   VStack(alignment:.leading,spacing:16){
    HStack{Label("随机密码",systemImage:"key.fill").font(.subheadline.weight(.medium));Spacer()
     Button{roll()}label:{Image(systemName:"arrow.clockwise").frame(width:40,height:40).background(.white.opacity(0.18),in:Circle())}.accessibilityLabel("重新生成")}
    Text(shown ? generated:"•••• •••• •••• ••••").font(.system(size:21,weight:.semibold,design:.monospaced)).lineLimit(nil).fixedSize(horizontal:false,vertical:true).frame(minHeight:42).privacySensitive()
    Button{copy(generated)}label:{Label("复制密码",systemImage:"doc.on.doc").font(.subheadline.bold()).foregroundColor(blue).frame(maxWidth:.infinity,minHeight:45).background(.white,in:Capsule())}
   }.foregroundColor(.white).padding(20).background(Waves()).clipShape(RoundedRectangle(cornerRadius:26)).shadow(color:blue.opacity(0.18),radius:12,y:6)
   VStack(spacing:10){
    HStack{Text("密码长度");Spacer();Text("\(count)").bold().foregroundColor(.blue).monospacedDigit()}
    Slider(value:Binding(get:{Double(count)},set:{count=Int($0);roll()}),in:12...64,step:1)
    Divider()
    Toggle("包含特殊符号",isOn:$symbols).onChange(of:symbols){_ in roll()}
   }.padding(18).panel()
   HStack{
    TextField("记录名称（可选）",text:$label).submitLabel(.done)
    Button("保存"){
     var r=fresh("生成的密码");r["platform"]=label.isEmpty ? "随机密码":label;r["pass"]=generated;r["changed"]=stamp()
     v.write(r,tag){label="";roll()}
    }.buttonStyle(.borderedProminent).buttonBorderShape(.capsule).disabled(!v.online || v.busy)
   }.padding(14).panel(19)
   if !rows.isEmpty{Text("已保存 · \(rows.count)").font(.subheadline.bold()).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading);records(rows)}
  }
 }
 var settings:some View{
  VStack(spacing:18){
   header("我的")
   HStack(spacing:14){
    Jewel(size:57)
    VStack(alignment:.leading,spacing:6){
     Text(serverName).font(.title3.bold())
     Text("\(v.entries.filter{!$0.deleted}.count) 条记录").font(.subheadline).foregroundStyle(.secondary)
    };Spacer()
    Label(v.online ? "已连接":"离线",systemImage:v.online ? "checkmark.icloud.fill":"icloud.slash").font(.caption.bold()).foregroundColor(v.online ? .green:.orange)
   }.padding(18).panel()
   VStack(spacing:14){
    HStack{SymbolTile(name:"externaldrive.fill");Text("服务器");Spacer();Text(v.host).font(.caption).foregroundStyle(.secondary).textSelection(.enabled).multilineTextAlignment(.trailing)}

   }.padding(17).panel()
   VStack(spacing:14){
    HStack{SymbolTile(name:"faceid",color:.indigo)
     Toggle("生物识别",isOn:Binding(get:{quick},set:{on in if on{v.perform{try v.enable()}}else{Quick.forget()}}))}
    Divider()
    HStack{SymbolTile(name:"timer",color:.orange);Text("自动锁定");Spacer();Text("\(v.data?["timeout"] as? Int ?? 5) 分钟").foregroundStyle(.secondary)}
   }.padding(17).panel()
   Button{v.lock()}label:{Label("立即锁定",systemImage:"lock.fill").foregroundColor(.red).frame(maxWidth:.infinity,minHeight:54)}.panel(19)
   Text("密码集  ·  2.0.1").font(.caption).foregroundStyle(.secondary)
  }
 }


 var dock:some View{
  HStack(spacing:0){
   ForEach(0..<4,id:\.self){i in
    let on=tab==i
    Button{
     withAnimation(.easeOut(duration:0.18)){tab=i;shown=false}
    }label:{
     VStack(spacing:4){
      Image(systemName:["key","timer","dice","person"][i]).font(.system(size:20,weight:on ? .semibold:.regular)).frame(height:23)
      Text(["密码","验证码","生成器","我的"][i]).font(.system(size:12,weight:on ? .semibold:.medium))
     }.foregroundColor(on ? .blue:.secondary).frame(maxWidth:.infinity,minHeight:55)
      .background(Color.blue.opacity(on ? 0.11:0),in:Capsule())
    }.accessibilityAddTraits(on ? .isSelected:[])
   }
  }.padding(5).frame(maxWidth:430).background(.regularMaterial,in:Capsule())
   .overlay(Capsule().stroke(.white.opacity(0.36))).shadow(color:.indigo.opacity(0.10),radius:9,y:3)
   .padding(.horizontal,16).padding(.top,4).padding(.bottom,6)
 }
 var body:some View{
  NavigationStack(path:$path){
   ScrollView{
    Group{
     switch tab{case 0:home;case 1:codes;case 2:generator;default:settings}
    }.insetPage()
   }.id(tab).scrollDismissesKeyboard(.interactively).refreshable{v.perform{try await v.load()}}
    .safeAreaInset(edge:.bottom,spacing:0){if !keyboard{dock}}
    .background(Sky()).toolbar(.hidden,for:.navigationBar)
    .navigationDestination(for:String.self){id in detail(id).toolbar(.visible,for:.navigationBar)}
  }
  .onReceive(NotificationCenter.default.publisher(for:UIResponder.keyboardWillShowNotification)){_ in keyboard=true}
  .onReceive(NotificationCenter.default.publisher(for:UIResponder.keyboardWillHideNotification)){_ in keyboard=false}
  .sheet(item:$draft,onDismiss:{keyboard=false}){d in Editor(d:d)}
  .overlay(alignment:.bottom){
   if copied || !v.message.isEmpty || !v.online{
    Text(copied ? "已复制":(!v.message.isEmpty ? v.message:"离线只读")).font(.footnote.bold()).padding(.horizontal,18).padding(.vertical,10).background(.regularMaterial,in:Capsule()).padding(.bottom,66).allowsHitTesting(false)
   }
  }
  .simultaneousGesture(DragGesture(minimumDistance:0).onChanged{_ in last=Date()})
  .task{while !Task.isCancelled{
   try? await Task.sleep(nanoseconds:12_000_000_000)
   if Task.isCancelled{return}
   if Date().timeIntervalSince(last)>Double(v.data?["timeout"] as? Int ?? 5)*60{v.lock();return}
   if draft==nil && !v.busy && v.online{v.perform{try await v.load(silent:true)}}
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
    Section{HStack{Spacer();Mark(row:d.row,size:62);Spacer()}}.listRowBackground(Color.clear)
    Section("登录信息"){ForEach(["platform","name","user","pass","link"],id:\.self){k in
     let text=Binding<String>(get:{d.row.str(k)},set:{d.row[k]=$0})
     VStack(alignment:.leading){Text(names[k]!).font(.caption).foregroundStyle(.secondary)
      if (k=="pass" || k=="totp") && !visible{SecureField(names[k]!,text:text)}
      else{TextField(names[k]!,text:text,axis:.vertical).textInputAutocapitalization(.never).autocorrectionDisabled()}
     }
    }
    Toggle("显示密码和密钥",isOn:$visible)
    Button("生成随机密码"){d.row["pass"]=randomPass(20)}
    }
    Section("分类与补充"){
    ForEach(["group","totp","note","tags"],id:\.self){k in
     let text=Binding<String>(get:{d.row.str(k)},set:{d.row[k]=$0})
     if k=="totp" && !visible{SecureField(names[k]!,text:text)}
     else{TextField(names[k]!,text:text,axis:.vertical).textInputAutocapitalization(.never).autocorrectionDisabled()}
    }
    Menu("选择已有分组"){ForEach(Array(Set(v.entries.map{$0.str("group")}.filter{!$0.isEmpty})).sorted(),id:\.self){g in Button(g){d.row["group"]=g}}}
    }
    if !v.message.isEmpty{Text(v.message).foregroundColor(.red)}
   }.scrollContentBackground(.hidden).background(Sky()).navigationTitle(v.entries.contains{$0.identity==d.row.identity} ? "编辑记录":"新建记录").navigationBarTitleDisplayMode(.inline).toolbar{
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




