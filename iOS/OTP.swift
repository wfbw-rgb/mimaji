import CryptoKit
import SwiftUI

struct CodeView:View {
 let source:String
 let copy:(String)->Void
 var body:some View{
  TimelineView(.periodic(from:.now,by:1)){tick in
   if let (code,remaining)=Self.code(source,tick.date){
    HStack{
     Text(code).font(.title2.monospacedDigit().bold()).privacySensitive()
     Spacer()
     Text("\(remaining) 秒").font(.caption).foregroundStyle(.secondary)
     Button{copy(code)}label:{Image(systemName:"doc.on.doc")}.buttonStyle(.borderless)
    }
   }else{Text("无法识别验证码密钥").foregroundStyle(.orange)}
  }
 }
 static func code(_ input:String,_ date:Date)->(String,Int)?{
  var secret=input.trimmingCharacters(in:.whitespacesAndNewlines)
  var period=30,digits=6,algo="SHA1"
  if secret.lowercased().hasPrefix("otpauth://"){
   guard let url=URLComponents(string:secret),url.host=="totp" else{return nil}
   func param(_ k:String)->String?{url.queryItems?.first{$0.name==k}?.value}
   secret=param("secret") ?? ""
   period=Int(param("period") ?? "30") ?? 0
   digits=Int(param("digits") ?? "6") ?? 0
   algo=(param("algorithm") ?? "SHA1").uppercased().replacingOccurrences(of:"-",with:"")
  }
  guard (10...300).contains(period),[6,8].contains(digits) else{return nil}
  let alphabet=Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
  var bytes=Data(),bits=0,n=0,count=0
  for char in secret.uppercased() where !char.isWhitespace && char != "-" && char != "="{
   guard let v=alphabet.firstIndex(of:char) else{return nil}
   n=(n<<5)|v;bits+=5;count+=1
   if bits>=8{bits-=8;bytes.append(UInt8(truncatingIfNeeded:n>>bits))}
  }
  guard !bytes.isEmpty,![1,3,6].contains(count%8) else{return nil}
  let t=Int(date.timeIntervalSince1970)
  let key=SymmetricKey(data:bytes)
  var counter=UInt64(t/period).bigEndian
  let payload=withUnsafeBytes(of:&counter){Data($0)}
  let mac:[UInt8]
  switch algo{
  case "SHA1":mac=Array(HMAC<Insecure.SHA1>.authenticationCode(for:payload,using:key))
  case "SHA256":mac=Array(HMAC<SHA256>.authenticationCode(for:payload,using:key))
  case "SHA512":mac=Array(HMAC<SHA512>.authenticationCode(for:payload,using:key))
  default:return nil
  }
  let offset=Int(mac[mac.count-1]&15)
  let number=mac[offset..<(offset+4)].reduce(0){($0<<8)|Int($1)} & 0x7fffffff
  return (String(format:"%0*d",digits,number % (digits==6 ? 1000000:100000000)),period-t%period)
 }
}
