import SwiftUI
import UniformTypeIdentifiers

@main struct Mimaji:App {
 @StateObject var store=Vault()
 @Environment(\.scenePhase) var phase
 var body:some Scene{
  WindowGroup{
   ZStack{
    Color(red:239/255,green:244/255,blue:252/255).ignoresSafeArea()
    if store.open{NativeLibrary().id(store.sessionID)}else{Gate()}
    if phase != .active{
     Color(uiColor:.systemBackground).ignoresSafeArea().overlay(Image(systemName:"lock.fill").font(.largeTitle))
    }
   }.environmentObject(store).preferredColorScheme(.light)
   .onChange(of:phase){p in
    if p == .background{store.lock()}
    else if p == .active && !store.host.isEmpty && !store.busy && !store.open && store.snapshot != nil{
     store.perform{try await store.load()}
    }
   }
   .task{if !store.host.isEmpty{store.perform{try await store.load()}}else{Quick.forget()}}
  }
 }
}
struct Gate:View{
 @EnvironmentObject var v:Vault
 @Environment(\.scenePhase) var phase
 @State var address=""
 @State var password=""
 @State var code=""
 @State var editing=false
 @State var confirm=false
 @State var visible=false
 @State var details=false
 @AppStorage("quick") var quick=false
 @AppStorage("serverName") var serverName="我的 NAS"
 @State var name=""
 var adding:Bool{v.host.isEmpty || editing}
 var title:String{adding ? (editing ? "管理服务器":"连接密码集"):v.needsCode ? "验证设备":"密码集"}
 var body:some View{
  GeometryReader{geo in
   ZStack{
    LinearGradient(colors:[Color(red:0.79,green:0.93,blue:1),Color(red:0.69,green:0.79,blue:1),Color(red:0.91,green:0.9,blue:1)],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
    Circle().fill(.white.opacity(0.32)).frame(width:520,height:520).blur(radius:32).offset(x:180,y:-320).allowsHitTesting(false)
    ScrollView{
     VStack(spacing:18){
      VStack(spacing:16){
       if let image=UIImage(named:"Icon60"){
        Image(uiImage:image).resizable().frame(width:76,height:76).clipShape(RoundedRectangle(cornerRadius:20)).shadow(color:.blue.opacity(0.23),radius:14,y:8)
       }
       Text(title).font(.system(size:29,weight:.bold,design:.rounded))
       if adding{setup}else{login}
       if v.busy{ProgressView().tint(.blue)}
       if !v.message.isEmpty{Text(v.message).font(.footnote).foregroundColor(.red).multilineTextAlignment(.center)}
      }
      .disabled(v.busy).padding(24).padding(.vertical,8)
      .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:34,style:.continuous))
      .overlay(RoundedRectangle(cornerRadius:34,style:.continuous).stroke(.white.opacity(0.85)))
      .shadow(color:.indigo.opacity(0.13),radius:30,y:16)
      Text("密码集   ·   iOS 2.0.0").font(.caption).foregroundStyle(.secondary)
     }.frame(maxWidth:420).padding(20).frame(maxWidth:.infinity,minHeight:geo.size.height)
    }.scrollDismissesKeyboard(.interactively)
   }.frame(width:geo.size.width,height:geo.size.height).clipped()
  }.onChange(of:phase){p in if p == .background{code="";password="";visible=false}}
  .confirmationDialog("切换后清除本机旧服务缓存与快捷解锁，NAS 数据保留",isPresented:$confirm){
   Button("切换服务",role:.destructive){connect()}
  }
 }
 func connect(){
  v.perform{
   let next=try v.validAddress(address)
   if next != v.host{
    try await v.select(next)
    code="";password="";visible=false
   }
   let label=name.trimmingCharacters(in:.whitespacesAndNewlines)
   serverName=label.isEmpty ? "我的 NAS":String(label.prefix(24))
   editing=false;details=false
   if !v.online && !v.needsCode{try await v.load()}
  }
 }
 var setup:some View{
  VStack(alignment:.leading,spacing:14){
   Text("服务地址仅需填写一次，之后自动连接。").font(.subheadline).foregroundStyle(.secondary)
   Text("服务器名称").font(.caption.bold()).foregroundStyle(.secondary)
   TextField("我的 NAS",text:$name).modifier(InputCard())
   Text("密码集 HTTPS 地址").font(.caption.bold()).foregroundStyle(.secondary)
   HStack{
    TextField("粘贴域名或完整网址",text:$address,axis:.vertical).lineLimit(1...4).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
    PasteButton(payloadType:String.self){items in if let item=items.first{address=item}}.labelStyle(.iconOnly).buttonBorderShape(.capsule)
   }.modifier(InputCard())
   Button{
    if editing,let next=try? v.validAddress(address),next != v.host{confirm=true}else{connect()}
   }label:{Label(editing ? "保存":"连接 NAS",systemImage:"arrow.right").frame(maxWidth:.infinity)}.buttonStyle(Primary()).disabled(address.isEmpty)
   if editing{Button("取消"){editing=false;v.message=""}.frame(maxWidth:.infinity)}
  }
 }
 var login:some View{
  VStack(spacing:15){
   Button{details.toggle()}label:{
    HStack{Circle().fill(v.online ? Color.green:Color.orange).frame(width:8,height:8)
     Text(serverName).lineLimit(1)
     Image(systemName:details ? "chevron.up":"chevron.down").font(.caption2)
    }.font(.subheadline.weight(.medium)).padding(.horizontal,14).padding(.vertical,8).background(.white.opacity(0.6),in:Capsule())
   }
   if details{Text(v.host).font(.footnote).textSelection(.enabled).foregroundStyle(.secondary)}
   if v.needsCode{
    SecureField("设备访问码",text:$code).modifier(InputCard())
    Button{let c=code;code="";v.perform{try await v.load(code:c)}}label:{Text("验证设备")}.buttonStyle(Primary()).disabled(code.isEmpty)
   }
   if let snap=v.snapshot{
    if !v.online{Text("离线只读 · "+snap.date.formatted()).font(.caption).foregroundStyle(.secondary)}
    HStack{
     if visible{TextField("主密码",text:$password).textInputAutocapitalization(.never).autocorrectionDisabled()}
     else{SecureField("主密码",text:$password)}
     Button{visible.toggle()}label:{Image(systemName:visible ? "eye.slash":"eye")}.accessibilityLabel("显示或隐藏主密码")
    }.modifier(InputCard()).onSubmit{unlock()}
    Button{unlock()}label:{Label("解锁",systemImage:"lock.open.fill")}.buttonStyle(Primary()).disabled(password.isEmpty)
    if quick{Button{v.perform{try await v.unlock(nil)}}label:{Label("面容或指纹解锁",systemImage:"faceid")}.padding(.vertical,4)}
   }
   if !v.online && !v.busy{Button("重新连接"){v.perform{try await v.load()}}}
   Button("管理服务器"){name=serverName;address=v.host;editing=true;v.message=""}.font(.footnote).foregroundStyle(.secondary)
  }
 }
 func unlock(){
  guard !password.isEmpty,!v.busy else{return}
  let p=password;password="";visible=false;v.perform{try await v.unlock(p)}
 }
}
struct InputCard:ViewModifier{
 func body(content:Content)->some View{content.padding(14).background(.white.opacity(0.76),in:RoundedRectangle(cornerRadius:16))}
}
struct Primary:ButtonStyle{
 @Environment(\.isEnabled) var enabled
 func makeBody(configuration:Configuration)->some View{
  configuration.label.font(.headline).foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:50)
   .background(.blue.gradient,in:RoundedRectangle(cornerRadius:16)).opacity(enabled ? (configuration.isPressed ? 0.72:1):0.45)
 }
}
