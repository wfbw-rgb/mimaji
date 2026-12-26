package cn.mimaji.personal;
import android.app.*;
import android.content.Intent;
import android.service.autofill.Dataset;
import android.view.autofill.*;

public final class FillActivity extends Main {
 @Override public String recipient(){
  String domain=getIntent().getStringExtra("domain");
  return getIntent().getStringExtra("pkg")+(domain==null||domain.isEmpty()?"":"\n页面声明的域名（未验证）\n"+domain);
 }
 @Override public void fill(String user,String pass){
  AutofillId uid=getIntent().getParcelableExtra("userId");
  AutofillId pid=getIntent().getParcelableExtra("passId");
  if(pid==null || pass.isEmpty())return;
  new AlertDialog.Builder(this).setTitle("确认向此应用填入密码？")
   .setMessage(recipient()+"\n\n账号："+user+"\n请核对应用和网站，来源不明请取消。")
   .setNegativeButton("取消",null)
   .setPositiveButton("填入",(d,i)->{
     Dataset.Builder b=new Dataset.Builder(FillService.label(this)).setValue(pid,AutofillValue.forText(pass));
     if(uid!=null)b.setValue(uid,AutofillValue.forText(user));
     setResult(RESULT_OK,new Intent().putExtra(AutofillManager.EXTRA_AUTHENTICATION_RESULT,b.build()));
     finish();
   }).show().getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE);
 }
 @Override protected void onStop(){super.onStop();finish();}
}
