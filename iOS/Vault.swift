import SwiftUI
import CommonCrypto
import CryptoKit
import LocalAuthentication
typealias Row=[String:Any]
struct Issue:LocalizedError {
 let errorDescription:String?
 init(_ s:String){errorDescription=s}
}
struct Box:Codable {
 var format:String
 var salt:Data
 var iv:Data
 var ct:Data
 func derive(_ pass:String)throws->Data {
  let p=Array(pass.utf8), s=Array(salt)
  var out=[UInt8](repeating:0,count:32)
  let status=p.withUnsafeBytes{ b in
   CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),b.baseAddress?.assumingMemoryBound(to:CChar.self),p.count,s,s.count,CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),600000,&out,32)
  }
  guard status==0 else{throw Issue("无法生成密钥")}
  return Data(out)
 }
 func decrypt(_ key:Data)throws->Row{
  guard format=="mimaji-1",iv.count==12,salt.count==16,
   let sealed=try? AES.GCM.SealedBox(combined:iv+ct),
   let raw=try? AES.GCM.open(sealed,using:SymmetricKey(data:key)),
   let obj=try JSONSerialization.jsonObject(with:raw) as? Row,obj["rows"] is [Row] else{throw Issue("主密码不正确或密码库已变更")}
  return obj
 }
 func encrypt(_ obj:Row,_ key:Data)throws->Box{
  let sealed=try AES.GCM.seal(JSONSerialization.data(withJSONObject:obj),using:SymmetricKey(data:key))
  return Box(format:format,salt:salt,iv:Data(sealed.nonce),ct:sealed.ciphertext+sealed.tag)
 }
}
struct Snapshot:Codable{
 let host:String
 let tag:String
 let box:Box
 let date:Date
 static var file:URL{FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask)[0].appendingPathComponent("vault.bin")}
}
enum Quick {
 static let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"cn.mimaji.quick",kSecAttrAccount as String:"vault"]
 static func forget(){SecItemDelete(query as CFDictionary);UserDefaults.standard.removeObject(forKey:"quick")}
 static func enable(_ data:Data)throws{
  guard let acl=SecAccessControlCreateWithFlags(nil,kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,.biometryCurrentSet,nil),LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,error:nil) else{throw Issue("请设置设备密码和面容或指纹")}
  forget()
  var q=query
  q[kSecAttrAccessControl as String]=acl
  q[kSecValueData as String]=data
  guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess else{throw Issue("钥匙串不可用，请检查签名权限")}
  UserDefaults.standard.set(true,forKey:"quick")
 }
 static func read()throws->Data{
  var q=query
  q[kSecReturnData as String]=true
  let c=LAContext()
  c.localizedReason="解锁密码集"
  q[kSecUseAuthenticationContext as String]=c
  var result:CFTypeRef?
  guard SecItemCopyMatching(q as CFDictionary,&result)==errSecSuccess,let data=result as? Data else{throw Issue("验证未完成，请用主密码解锁")}
  return data
 }
}
final class NoRedirect:NSObject,URLSessionTaskDelegate{
 func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){completionHandler(nil)}
}

@MainActor final class Vault:ObservableObject {
 @Published var host=UserDefaults.standard.string(forKey:"host") ?? ""
 @Published var message=""
 @Published var busy=false
 @Published var online=false
 @Published var needsCode=false
 @Published var snapshot:Snapshot?
 @Published var data:Row?
 private var key=Data()
 private var generation=0
 private let session=URLSession(configuration:.default,delegate:NoRedirect(),delegateQueue:nil)
 var rows:[Row]{data?["rows"] as? [Row] ?? []}
 var open:Bool{data != nil}
 func lock(){generation+=1;key=Data();data=nil;message=""}
 func reset(){
  lock(); Quick.forget(); snapshot=nil;online=false;needsCode=false
  try? FileManager.default.removeItem(at:Snapshot.file)
  HTTPCookieStorage.shared.cookies?.forEach{HTTPCookieStorage.shared.deleteCookie($0)}
  host=""; UserDefaults.standard.removeObject(forKey:"host")
 }
 func configure(_ address:String)throws{
  let a=address.trimmingCharacters(in:.whitespacesAndNewlines)
  guard var u=URLComponents(string:a.contains("://") ? a:"https://"+a),u.scheme=="https",!(u.host ?? "").isEmpty,u.user==nil,u.password==nil,u.query==nil,u.fragment==nil,["","/"].contains(u.path) else{throw Issue("请填写 HTTPS 服务地址，可包含端口")}
  u.path=""
  guard let url=u.url else{throw Issue("地址无效")}
  host=url.absoluteString
  UserDefaults.standard.set(host,forKey:"host")
 }
 func perform(_ block:@escaping @MainActor () async throws->Void){
  guard !busy else{return}
  busy=true;message=""
  Task{defer{busy=false};do{try await block()}catch{message=error.localizedDescription}}
 }
 func send(_ path:String,body:Data?=nil,tag:String?=nil)async throws->(Data,HTTPURLResponse){
  guard let url=URL(string:host+path) else{throw Issue("服务地址无效")}
  var r=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:15)
  r.setValue("1",forHTTPHeaderField:"X-Mimaji")
  r.httpBody=body
  r.httpMethod=tag != nil ? "PUT":body == nil ? "GET":"POST"
  r.setValue(tag,forHTTPHeaderField:"If-Match")
  let (bytes,resp)=try await session.data(for:r)
  guard let h=resp as? HTTPURLResponse else{throw Issue("服务响应无效")}
  switch h.statusCode{
  case 200,204:return (bytes,h)
  case 401:needsCode=true;online=false;throw Issue("请验证设备访问码")
  case 412:online=false;throw Issue("其他设备已修改密码库。请返回列表刷新，再重新编辑。")
  case 429:throw Issue("尝试过多，请稍后再试")
  default:throw Issue("服务返回 HTTP \(h.statusCode)")
  }
 }
 func load(code:String?=nil,silent:Bool=false)async throws{
  let g=generation
  if !open,let bytes=try? Data(contentsOf:Snapshot.file),let cache=try? JSONDecoder().decode(Snapshot.self,from:bytes),cache.host==host{snapshot=cache}
  if !silent{online=false}
  var received=false
  defer{if !received && g==generation{online=false}}
  if let code=code{_=try await send("/api/connect",body:Data(code.trimmingCharacters(in:.whitespacesAndNewlines).utf8))}
  let (bytes,h)=try await send("/api/vault")
  guard g==generation else{return}
  guard let tag=h.value(forHTTPHeaderField:"ETag"),!bytes.isEmpty else{throw Issue("请确认已在网页端创建密码库")}
  let box=try JSONDecoder().decode(Box.self,from:bytes)
  if let prev=snapshot,prev.box.salt != box.salt{Quick.forget();lock()}
  if open{data=try box.decrypt(key)}
  snapshot=Snapshot(host:host,tag:tag,box:box,date:Date())
  received=true;needsCode=false;online=true
  if open{cache()}
 }
 func cache(){
  do{try JSONEncoder().encode(snapshot).write(to:Snapshot.file,options:[.atomic,.completeFileProtection])}catch{message="缓存写入失败"}
 }
 func unlock(_ password:String?)async throws{
  guard let box=snapshot?.box else{return}
  let g=generation
  let k=try await Task.detached{try password.map{try box.derive($0)} ?? Quick.read()}.value
  let obj=try box.decrypt(k)
  guard g==generation else{return}
  data=obj;key=k
  if online{cache()}
 }
 func enable()throws{guard open else{return};try Quick.enable(key)}
 func save(_ row:Row,base:String)async throws{
  guard online,let old=snapshot,old.tag==base,var obj=data,let uid=row["uid"] as? String else{throw Issue("请刷新后重新编辑")}
  var list=rows
  if let i=list.firstIndex(where:{$0["uid"] as? String==uid}){list[i]=row}else{list.insert(row,at:0)}
  obj["rows"]=list
  let box=try old.box.encrypt(obj,key)
  let g=generation
  let (_,h)=try await send("/api/vault",body:JSONEncoder().encode(box),tag:base)
  guard g==generation,let tag=h.value(forHTTPHeaderField:"ETag") else{throw Issue("请重新连接并核对保存结果")}
  snapshot=Snapshot(host:host,tag:tag,box:box,date:Date())
  data=obj;cache()
 }
}
