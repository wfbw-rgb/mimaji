import SwiftUI
import WebKit
import UniformTypeIdentifiers

struct LibraryWeb:UIViewRepresentable {
 @EnvironmentObject var v:Vault
 func makeCoordinator()->Bridge{Bridge(v)}
 func makeUIView(context:Context)->WKWebView{
  let config=WKWebViewConfiguration()
  config.websiteDataStore = .nonPersistent()
  config.userContentController.addScriptMessageHandler(context.coordinator,contentWorld:.page,name:"vault")
  let web=WKWebView(frame:.zero,configuration:config)
  let edge=UIScreenEdgePanGestureRecognizer(target:context.coordinator,action:#selector(Bridge.goBack(_:)))
  edge.edges = .left
  web.addGestureRecognizer(edge)
  web.scrollView.panGestureRecognizer.require(toFail:edge)
  web.uiDelegate=context.coordinator
  web.navigationDelegate=context.coordinator
  web.scrollView.contentInsetAdjustmentBehavior = .never
  web.scrollView.bounces=false
  web.isOpaque=false
  web.backgroundColor=UIColor(red:239/255,green:244/255,blue:252/255,alpha:1)
  web.scrollView.backgroundColor=web.backgroundColor
  web.scrollView.keyboardDismissMode = .onDrag
  web.allowsLinkPreview=false
  let page=Bridge.page
  context.coordinator.beginLoading()
  web.loadFileURL(page,allowingReadAccessTo:page.deletingLastPathComponent())
  return web
 }
 func updateUIView(_ web:WKWebView,context:Context){}
 static func dismantleUIView(_ web:WKWebView,coordinator:Bridge){
  web.configuration.userContentController.removeScriptMessageHandler(forName:"vault",contentWorld:.page)
  web.stopLoading()
 }
}

@MainActor final class Bridge:NSObject,WKScriptMessageHandlerWithReply,WKNavigationDelegate,WKUIDelegate {
 @objc func goBack(_ gesture:UIScreenEdgePanGestureRecognizer){
  guard gesture.state == .ended,let web=gesture.view as? WKWebView,session==v.sessionID else{return}
  let x=gesture.translation(in:web).x
  guard x>72 || (x>24 && gesture.velocity(in:web).x>460) else{return}
  web.evaluateJavaScript("typeof edgeBack==='function' && edgeBack()")
 }
 static let page=Bundle.main.bundleURL.appendingPathComponent("Web/index.html")
 let v:Vault
 let session:UUID
 var ready=false
 func beginLoading(){
  Task{[weak self] in
   try? await Task.sleep(nanoseconds:15_000_000_000)
   guard let bridge=self,!bridge.ready,bridge.v.open,bridge.session==bridge.v.sessionID else{return}
   bridge.v.lock()
   bridge.v.message="本机界面未能打开，请重新解锁"
  }
 }
 init(_ vault:Vault){v=vault;session=vault.sessionID}
 func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
  decisionHandler(action.request.url?.standardizedFileURL==Self.page.standardizedFileURL && action.targetFrame?.isMainFrame==true ? .allow:.cancel)
 }
 func webViewWebContentProcessDidTerminate(_ webView:WKWebView){if session==v.sessionID{v.lock()}}
 func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){
  if session==v.sessionID{v.lock();v.message="本地页面加载失败，请重新解锁"}
 }
 func webView(_ webView:WKWebView,runJavaScriptConfirmPanelWithMessage message:String,initiatedByFrame frame:WKFrameInfo,completionHandler:@escaping(Bool)->Void){
  guard let presenter=webView.window?.rootViewController,presenter.presentedViewController==nil else{completionHandler(false);return}
  let alert=UIAlertController(title:"密码集",message:message,preferredStyle:.alert)
  alert.addAction(UIAlertAction(title:"取消",style:.cancel){_ in completionHandler(false)})
  alert.addAction(UIAlertAction(title:"确定",style:.default){_ in completionHandler(true)})
  presenter.present(alert,animated:true)
 }
 func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage,replyHandler:@escaping(Any?,String?)->Void){
  guard message.frameInfo.isMainFrame,message.webView?.url?.standardizedFileURL==Self.page.standardizedFileURL,
        session==v.sessionID,v.open,let args=message.body as? Row,let op=args["op"] as? String else{replyHandler(nil,"请重新解锁");return}
  let text=args["value"] as? String ?? ""
  let base=args["tag"] as? String ?? ""
  Task{@MainActor in
   do{
    guard session==v.sessionID,v.open else{throw Issue("已锁定")}
    switch op{
    case "ready":ready=true;replyHandler(true,nil)
    case "lock":replyHandler(true,nil);v.lock();return
    case "read","refresh":
     if op=="refresh"{
      guard !v.busy else{throw Issue("正在保存")}
      v.busy=true
      defer{v.busy=false}
      try await v.load(silent:true)
     }
     guard session==v.sessionID,let snap=v.snapshot,let data=v.data else{throw Issue("请重新解锁")}
     var payload:Row=["tag":snap.tag,"online":v.online,"quick":UserDefaults.standard.bool(forKey:"quick"),"name":UserDefaults.standard.string(forKey:"serverName") ?? "我的 NAS","host":v.host]
     if base != snap.tag{payload["db"]=data}
     replyHandler(payload,nil)
    case "save","change":
     guard !v.busy else{throw Issue("同步中，请稍后保存")}
     v.busy=true
     defer{v.busy=false}
     if op=="change"{
      try await v.change(args["old"] as? String ?? "",text,base:base)
     }else{
      guard let obj=args["db"] as? Row else{throw Issue("数据无效")}
      try await v.save(obj,base:base)
     }
     replyHandler(v.snapshot?.tag,nil)
    case "quick":
     if UserDefaults.standard.bool(forKey:"quick"){Quick.forget()}else{try v.enable()}
     replyHandler(UserDefaults.standard.bool(forKey:"quick"),nil)
    case "logout":
     _=try await v.send("/api/logout",body:Data())
     Quick.forget()
     try? FileManager.default.removeItem(at:Snapshot.file)
     v.snapshot=nil;v.online=false;v.needsCode=true
     replyHandler(true,nil);v.lock()
    case "copy":
     UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier:text]],options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(45)])
     replyHandler(true,nil)
    case "otp":
     guard let code=CodeView.code(text,Date()) else{throw Issue("验证码密钥无效")}
     replyHandler(code.0,nil)
    case "open":
     guard let u=URL(string:text),["https","http"].contains(u.scheme ?? ""),u.host != nil,u.user==nil,u.password==nil else{throw Issue("网址无效")}
     guard await UIApplication.shared.open(u) else{throw Issue("无法打开网站")}
     replyHandler(true,nil)
    case "decode":
     guard let raw=args["box"] as? Row,let salt=raw["salt"] as? String,let iv=raw["iv"] as? String,let ct=raw["ct"] as? String,
           let s=Data(base64Encoded:salt),let i=Data(base64Encoded:iv),let c=Data(base64Encoded:ct) else{throw Issue("加密备份格式无效")}
     let box=Box(format:"mimaji-1",salt:s,iv:i,ct:c)
     let k=try await Task.detached{try box.derive(text)}.value
     guard v.open,session==v.sessionID else{throw Issue("请重新解锁")}
     replyHandler(try box.decrypt(k),nil)
    case "export":
     guard let snap=v.snapshot,let web=message.webView,let presenter=web.window?.rootViewController else{throw Issue("备份不可用")}
     let file=FileManager.default.temporaryDirectory.appendingPathComponent("密码集-\(Int(Date().timeIntervalSince1970)).json")
     try JSONEncoder().encode(snap.box).write(to:file,options:[.atomic,.completeFileProtection])
     let share=UIActivityViewController(activityItems:[file],applicationActivities:nil)
     share.popoverPresentationController?.sourceView=web
     share.popoverPresentationController?.sourceRect=CGRect(x:web.bounds.midX,y:web.bounds.midY,width:1,height:1)
     share.completionWithItemsHandler={_,_,_,_ in try? FileManager.default.removeItem(at:file)}
     presenter.present(share,animated:true)
     replyHandler(true,nil)
    case "log":
     if let list=args["list"] as? [Row]{UserDefaults.standard.set(Array(list.prefix(300)),forKey:"events")}
     replyHandler(UserDefaults.standard.array(forKey:"events") ?? [],nil)
    default:throw Issue("操作不可用")
    }
   }catch{replyHandler(nil,error.localizedDescription)}
  }
 }
}
