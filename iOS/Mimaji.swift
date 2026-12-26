import SwiftUI
import UniformTypeIdentifiers

@main struct Mimaji:App {
 @StateObject var store=Vault()
 @Environment(\.scenePhase) var phase
 var body:some Scene{
  WindowGroup{
   ZStack{
    if store.open{LibraryView()}else{Gate()}
    if phase != .active{Color(uiColor:.systemBackground).ignoresSafeArea().overlay(Image(systemName:"lock.fill").font(.largeTitle))}
   }.environmentObject(store)
   .onChange(of:phase){p in if p == .background{store.lock()}else if p == .active && !store.host.isEmpty && !store.busy && !store.open && store.snapshot != nil{store.perform{try await store.load()}}}
   .task{if !store.host.isEmpty{store.perform{try await store.load()}}else{Quick.forget()}}
  }
 }
}
struct Gate:View{
 @EnvironmentObject var v:Vault
 @State var address=""
 @State var password=""
 @State var code=""
 @State var confirm=false
 @AppStorage("quick") var quick=false
 var body:some View{
  ZStack{
   LinearGradient(colors:[Color.cyan.opacity(0.22),Color.blue.opacity(0.08),Color.indigo.opacity(0.2)],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
   ScrollView{
    VStack(spacing:18){
     Image(systemName:"key.fill").font(.system(size:40)).foregroundStyle(.white).frame(width:86,height:86).background(.blue.gradient,in:RoundedRectangle(cornerRadius:24))
     Text("密码集").font(.largeTitle.bold())
     if v.host.isEmpty{
      Text("连接你的私人密码库").foregroundStyle(.secondary)
      TextField("https://vault.example.com",text:$address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
      Button("连接 NAS"){v.perform{try v.configure(address);try await v.load()}}
     }else{
      Text(v.host).font(.footnote).foregroundStyle(.secondary)
      if v.needsCode{
       SecureField("设备访问码",text:$code)
       Button("验证设备"){let c=code;code="";v.perform{try await v.load(code:c)}}
      }
      if let snap=v.snapshot{
       if !v.online{Text("只读缓存 · "+snap.date.formatted()).font(.caption).foregroundStyle(.orange)}
       SecureField("主密码",text:$password)
       Button("解锁"){let p=password;password="";v.perform{try await v.unlock(p)}}.disabled(password.isEmpty)
       if quick{Button{v.perform{try await v.unlock(nil)}}label:{Label("面容或指纹解锁",systemImage:"faceid")}.buttonStyle(.bordered)}
      }
      if !v.online{Button("重新连接"){v.perform{try await v.load()}}.buttonStyle(.plain)}
      Button("切换服务"){confirm=true}.buttonStyle(.plain).foregroundStyle(.blue)
     }
     if v.busy{ProgressView()}
     Text(v.message).foregroundStyle(.red).font(.footnote)
    }.textFieldStyle(.roundedBorder).buttonStyle(.borderedProminent).controlSize(.large).disabled(v.busy)
    .padding(26).frame(maxWidth:430).background(.regularMaterial,in:RoundedRectangle(cornerRadius:32)).padding(20).padding(.top,60)
   }
  }.confirmationDialog("清除本机缓存和快捷解锁？",isPresented:$confirm){Button("清除并切换",role:.destructive){password="";code="";v.reset()}}
 }
}
struct Entry:Identifiable{
 let row:Row
 var id:String{str("uid")}
 func str(_ k:String)->String{row[k] as? String ?? ""}
 var name:String{str("platform").isEmpty ? str("name"):str("platform")}
 var trash:Bool{((row["trash"] as? NSNumber)?.int64Value ?? 0) > 0}
}
struct LibraryView:View{
 @EnvironmentObject var v:Vault
 @AppStorage("quick") var quick=false
 @AppStorage("mask") var mask=true
 @State var query=""
 @State var group=""
 @State var fav=false
 @State var trash=false
 @State var edit:Entry?
 var entries:[Entry]{v.rows.map{Entry(row:$0)}.filter{e in
  e.trash==trash && (!fav || e.row["fav"] as? Bool==true) && (group.isEmpty || group==e.str("group")) && (query.isEmpty || [e.name,e.str("user"),e.str("group"),e.str("link")].joined(separator:" ").localizedCaseInsensitiveContains(query))
 }}
 var body:some View{
  NavigationStack{
   List{
    Section{
     Button{v.perform{try await v.load()}}label:{
      Label(v.online ? "已同步 · 点击刷新":"离线只读 · 重新连接",systemImage:v.online ? "checkmark.icloud":"icloud.slash").font(.subheadline)
     }
     if !v.message.isEmpty{Text(v.message).foregroundStyle(.orange)}
     if !group.isEmpty{Button(group+" ×"){group=""}}
    }
    Section("\(entries.count) 条记录"){
     ForEach(entries){e in
      Button{edit=e}label:{
       HStack(spacing:14){
        Text(String(e.name.prefix(1))).font(.headline).foregroundStyle(.white).frame(width:42,height:42).background(.blue.gradient,in:RoundedRectangle(cornerRadius:13))
        VStack(alignment:.leading,spacing:4){
         Text(e.name).font(.headline).foregroundStyle(.primary)
         Text(mask ? "••••••••":e.str("user")).font(.subheadline).foregroundStyle(.secondary)
        }.lineLimit(1)
        Spacer()
        if e.row["fav"] as? Bool==true{Image(systemName:"star.fill").foregroundStyle(.yellow)}
        Image(systemName:"chevron.right").font(.caption).foregroundStyle(.secondary)
       }
      }.buttonStyle(.plain).disabled(v.busy)
     }
    }
   }.navigationTitle(trash ? "回收站":fav ? "我的收藏":"密码集")
   .searchable(text:$query,prompt:"搜索名称、账号、分组")
   .refreshable{if !v.busy{v.perform{try await v.load()}}}
   .toolbar{
    ToolbarItem(placement:.navigationBarLeading){Button{v.lock()}label:{Image(systemName:"lock.fill")}}
    ToolbarItemGroup(placement:.navigationBarTrailing){
     Menu{
      Toggle("隐藏账号",isOn:$mask)
      Toggle("仅看收藏",isOn:$fav)
      Toggle("查看回收站",isOn:$trash)
      Menu("按分组筛选"){
       Button("所有分组"){group=""}
       ForEach(Set(v.rows.compactMap{$0["group"] as? String}.filter{!$0.isEmpty}).sorted(),id:\.self){s in Button(s){group=s}}
      }
      Button(quick ? "关闭生物识别":"开启面容或指纹解锁"){
       if quick{Quick.forget()}else{v.perform{try v.enable()}}
      }
     }label:{Image(systemName:"ellipsis.circle")}
     Button{edit=Entry(row:["uid":UUID().uuidString,"kind":"登录账号"])}label:{Image(systemName:"plus")}.disabled(!v.online || v.busy)
    }
   }.task{
    while !Task.isCancelled{
     do{try await Task.sleep(nanoseconds:30_000_000_000)}catch{return}
     if edit==nil && v.open && v.online && !v.busy{v.perform{try await v.load(silent:true)}}
    }
   }.sheet(item:$edit){e in Detail(entry:e,base:v.snapshot?.tag ?? "")}
  }
 }
}

struct Detail:View{
 @EnvironmentObject var v:Vault
 @Environment(\.dismiss) var dismiss
 @Environment(\.scenePhase) var phase
 let entry:Entry
 let base:String
 @State var changes=[String:String]()
 @State var show=false
 @State var copied=false
 @State var favorite:Bool?

 func val(_ k:String)->String{changes[k] ?? entry.str(k)}
 func field(_ k:String,_ title:String,_ secret:Bool=false)->some View{
  let b=Binding<String>(get:{val(k)},set:{changes[k]=$0})
  return HStack{
   Group{if secret && !show{SecureField(title,text:b)}else{TextField(title,text:b,axis:.vertical)}}.textInputAutocapitalization(.never).autocorrectionDisabled().disabled(!v.online)
   if secret{Button{show.toggle()}label:{Image(systemName:show ? "eye.slash":"eye")}}
   if !val(k).isEmpty{Button{copy(val(k))}label:{Image(systemName:"doc.on.doc")}}
  }.buttonStyle(.borderless)
 }
 func copy(_ s:String){
  UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier:s]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(45)])
  copied=true
 }
 func save(_ changeTrash:Bool=false){
  var row=entry.row
  for (k,value) in changes{row[k]=value}
  if let f=favorite{row["fav"]=f}
  let stamp=Int(Date().timeIntervalSince1970*1000)
  row["changed"]=stamp
  if changeTrash{row["trash"]=entry.trash ? 0:stamp}
  if !entry.str("pass").isEmpty && val("pass") != entry.str("pass"){
   var history=row["history"] as? [Row] ?? []
   history.insert(["name":"旧密码","value":entry.str("pass"),"secret":true],at:0)
   row["history"]=Array(history.prefix(5))
  }
  v.perform{try await v.save(row,base:base);dismiss()}
 }
 var body:some View{
  NavigationStack{
   Form{
    Section("登录信息"){
     field("platform","名称");field("user","账号");field("pass","密码",true)
     if v.online{Button("生成 24 位随机密码"){
      let alphabet=Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%&*")
      changes["pass"]=String((0..<24).map{_ in alphabet.randomElement()!});show=true
     }}
    }
    if !entry.str("totp").isEmpty{
     Section("动态验证码"){CodeView(source:entry.str("totp"),copy:copy)}
    }
    Section("资料"){
     field("link","网站")
     if let u=URL(string:val("link")),["https","http"].contains(u.scheme ?? ""),u.host != nil{Link("打开网站",destination:u)}
     field("group","分组");field("note","备注",true)
     Toggle("收藏",isOn:Binding(get:{favorite ?? (entry.row["fav"] as? Bool ?? false)},set:{favorite=$0})).disabled(!v.online)
    }
    if let fields=entry.row["fields"] as? [Row],!fields.isEmpty{
     Section("自定义字段"){ForEach(fields.indices,id:\.self){i in
      Button(fields[i]["name"] as? String ?? "复制"){copy(fields[i]["value"] as? String ?? "")}
     }}
    }
    if copied{Text("已复制，45 秒后过期").foregroundStyle(.secondary)}
    if !v.message.isEmpty{Text(v.message).foregroundStyle(.orange)}
    if v.online && !entry.name.isEmpty{Button(entry.trash ? "恢复记录":"移至回收站",role:.destructive){save(true)}}
   }.navigationTitle(entry.name.isEmpty ? "新增密码":"详细信息").navigationBarTitleDisplayMode(.inline)
   .toolbar{
    ToolbarItem(placement:.cancellationAction){Button("关闭"){dismiss()}}
    ToolbarItem(placement:.confirmationAction){Button("保存"){save()}.disabled(!v.online || val("platform").isEmpty)}
   }.disabled(v.busy).interactiveDismissDisabled(v.busy || !changes.isEmpty || favorite != nil)
   .overlay{if phase != .active{Color(uiColor:.systemBackground).ignoresSafeArea()}}
  }
 }
}
