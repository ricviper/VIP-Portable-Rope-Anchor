print("[VPRA012] registered crate selection / Immobile only; native physics and DeployRope\n");
function VPRA012Is(o,n){
 try{local a=Object.Named(n);return typeof o=="integer"&&o>0&&Object.Exists(o)&&a&&Object.InheritsFrom(o,a);}catch(e){return false;}
}
function VPRA012Arch(o){
 try{if(o&&Object.Exists(o))return Object.GetName(Object.Archetype(o));}catch(e){}
 return "?";
}
function VPRA012Prop(o,p,f){try{return Property.Get(o,p,f);}catch(e){return "?";}}
function VPRA012Held(o){
 try{local p=Object.Named("Player");return p&&Link.AnyExist("Contains",p,o);}catch(e){return false;}
}
function VPRA012Meta(o){
 try{local m=Object.Named("M-VPRA012Anchor");return m&&Object.HasMetaProperty(o,m);}catch(e){return false;}
}
function VPRA012Speed(o){
 try{if(!Physics.HasPhysics(o))return -1;local v=vector(0);Physics.GetVelocity(o,v);return v.Length();}catch(e){return -1;}
}
function VPRA012Owns(o){
 try{foreach(l in Link.GetAll("Owns",o,0))return true;foreach(l in Link.GetAll("Owns",0,o))return true;}catch(e){}
 return false;
}
function VPRA012State(o){
 try{return "pos="+Object.Position(o)+" speed="+VPRA012Speed(o)+" mass="+VPRA012Prop(o,"PhysAttr","Mass")+" immobile="+VPRA012Prop(o,"Immobile","")+" control="+VPRA012Prop(o,"PhysControl","Controls Active")+" meta="+VPRA012Meta(o);}catch(e){return "stateError="+e;}
}
 ::VPRA012Registry <- {};
 function VPRA012Register(o,reason){
  if(o<=0||!Object.Exists(o))return;
  if(!(o in VPRA012Registry)){
   VPRA012Registry[o]<-true;
   print("[VPRA012] REGISTER crate="+o+" reason="+reason+" arch="+VPRA012Arch(o)+"\n");
  }
 }
 class VPRA012Player extends SqRootScript
 {
  running=false;
  lastWeapon=-999999;
  lastRope=false;
  lastMode=-1;
  lastCount=-1;
  grace=-1;
  function Start(){
   if(self!=Object.Named("Player")||running)return;
   running=true;SetOneShotTimer("VPRA012PlayerPoll",0.10);
  }
  function OnBeginScript(){Start();}
  function OnSim(){if(message().starting)Start();}
  function OnTimer(){
   if(message().name!="VPRA012PlayerPoll")return;
   try{Poll();}catch(e){print("[VPRA012] PLAYER POLL ERROR "+e+"\n");}
   SetOneShotTimer("VPRA012PlayerPoll",0.15);
  }
  function Poll(){
   local now=Engine.SimTime(),w=DarkUI.InvWeapon();
   local ok=typeof w=="integer",rope=ok&&VPRA012Is(w,"RopeArrow");
   local ids=[],dead=[],carrying=false;
   foreach(o,v in VPRA012Registry){
    if(!Object.Exists(o)){dead.append(o);continue;}
    ids.append(o);
    if(VPRA012Held(o))carrying=true;
   }
   foreach(o in dead)delete VPRA012Registry[o];
   if(rope||carrying||!ok||(w!=0&&!rope))grace=-1;
   else if(lastRope)grace=now+1000;
   local mode=!carrying&&(rope||(ok&&w==0&&grace>=now&&grace-now<=1000));
   if(w!=lastWeapon||mode!=lastMode||ids.len()!=lastCount)
    print("[VPRA012] SELECTION t="+now+" weapon="+w+" arch="+VPRA012Arch(w)+" rope="+rope+" mode="+mode+" carrying="+carrying+" registered="+ids.len()+"\n");
   foreach(o in ids){
    if(mode||lastMode!=mode||VPRA012Meta(o))SendMessage(o,"VPRA012Sync",mode?1:0,now,0);
   }
   lastWeapon=w;lastRope=rope;lastMode=mode;lastCount=ids.len();
  }
 }
class VPRA012Crate extends SqRootScript
{
 function Subscribe(){
  try{if(self>0)Physics.SubscribeMsg(self,1);}catch(e){print("[VPRA012] SUBSCRIBE ERROR crate="+self+" "+e+"\n");}
 }
 function OnBeginScript(){Subscribe();VPRA012Register(self,"begin");}
 function OnSim(){if(message().starting){Subscribe();VPRA012Register(self,"sim");}}
 function OnPhysMadePhysical(){Subscribe();VPRA012Register(self,"physical");ResetStill();}
 function OnVPRA012Sync(){
  try{
   if(message().from!=Object.Named("Player"))return;
   Sync(message().data,message().data2);
  }catch(e){print("[VPRA012] SYNC ERROR crate="+self+" "+e+"\n");}
 }
 function Decision(reason,mode){
  if(IsDataSet("VPRA012LastDecision")&&GetData("VPRA012LastDecision")==reason)return;
  SetData("VPRA012LastDecision",reason);
  if(self==1098||reason=="arm"||reason=="native-immobile")
   print("[VPRA012] DECISION crate="+self+" reason="+reason+" mode="+mode+" t="+Engine.SimTime()+" "+VPRA012State(self)+"\n");
 }
 function ResetStill(){if(IsDataSet("VPRA012Still"))ClearData("VPRA012Still");}
 function ClearAnchors(){for(local i=0;i<32;i++){local k="VPRA012Arrow"+i;if(IsDataSet(k))ClearData(k);}}
 function Track(o){
  for(local i=0;i<32;i++){
   local k="VPRA012Arrow"+i;
   if(IsDataSet(k)&&GetData(k)==o)return;
  }
  for(local i=0;i<32;i++){
   local k="VPRA012Arrow"+i;
   if(!IsDataSet(k)){SetData(k,o);print("[VPRA012] TRACK crate="+self+" arrow="+o+" t="+Engine.SimTime()+"\n");return;}
  }
  print("[VPRA012] TRACK LIMIT crate="+self+"\n");
 }
 function Anchors(){
  local count=0;
  for(local i=0;i<32;i++){
   local k="VPRA012Arrow"+i;
   if(!IsDataSet(k))continue;
   local o=GetData(k);
   if(VPRA012Is(o,"RopeArrow")&&!Physics.HasPhysics(o)&&!VPRA012Held(o)&&VPRA012Owns(o))count++;
   else{ClearData(k);print("[VPRA012] ANCHOR LOST crate="+self+" arrow="+o+"\n");}
  }
  return count;
 }
 function Disarm(reason){
  try{
   local m=Object.Named("M-VPRA012Anchor");
   ResetStill();
   if(!m||!Object.HasMetaProperty(self,m))return;
   Object.RemoveMetaProperty(self,m);
   print("[VPRA012] DISARM crate="+self+" reason="+reason+" t="+Engine.SimTime()+" possessed="+Property.Possessed(self,"Immobile")+" "+VPRA012State(self)+"\n");
  }catch(e){print("[VPRA012] DISARM ERROR "+self+" "+e+"\n");}
 }
 function Sync(mode,now){
  if(!VPRA012Is(self,"Crate")){Decision("not-crate",mode);return;}
  if(!Physics.HasPhysics(self)||VPRA012Held(self)){Decision("held-or-nonphysical",mode);ClearAnchors();Disarm("held-or-nonphysical");return;}
  if(IsDataSet("VPRA012FrobUntil")){
   if(now<GetData("VPRA012FrobUntil"))return;
   ClearData("VPRA012FrobUntil");
  }
  local own=VPRA012Meta(self);
  local anchored=own?Anchors():0;
  if(anchored){Decision("anchored",mode);return;}
  if(!mode){Decision("weapon-off",mode);Disarm("weapon-off/no-anchor");return;}
  local speed=VPRA012Speed(self);
  if(speed<0||speed>0.05){Decision("moving",mode);Disarm("moving");return;}
  if(own){Decision("already-armed",mode);return;}
  // Never overwrite any author's explicit or inherited Immobile property.
  if(Property.Possessed(self,"Immobile")){Decision("native-immobile",mode);ResetStill();return;}
  if(!IsDataSet("VPRA012Still")){Decision("settling",mode);SetData("VPRA012Still",now);return;}
  local age=now-GetData("VPRA012Still");
  if(age<0){ResetStill();return;}
  if(age<300)return;
  local m=Object.Named("M-VPRA012Anchor");
  if(!m||!Property.Possessed(m,"Immobile")){Decision("meta-missing",mode);return;}
  Decision("arm",mode);Object.AddMetaProperty(self,m);
  print("[VPRA012] ARM crate="+self+" t="+now+" "+VPRA012State(self)+"\n");
 }

 function OnFrobWorldBegin(){
  try{if(message().Frobber==Object.Named("Player")){
   SetData("VPRA012FrobUntil",Engine.SimTime()+500);
   ClearAnchors();Disarm("crate-frob");
  }}catch(e){}
 }
 function OnContained(){
  try{
   if(message().container!=Object.Named("Player"))return;
   if(message().event==2){VPRA012Register(self,"picked-up");ClearAnchors();Disarm("crate-picked-up");}
   else if(message().event==3){VPRA012Register(self,"released");ResetStill();Subscribe();}
  }catch(e){}
 }
 function OnPhysCollision(){
  try{
   VPRA012Register(self,"collision");local o=message().collObj;
   if(!VPRA012Is(o,"RopeArrow")&&!VPRA012Is(o,"broadhead")&&!VPRA012Is(o,"water")&&!VPRA012Is(o,"firearr")&&!VPRA012Is(o,"EarthArrow")&&!VPRA012Is(o,"noise")&&!VPRA012Is(o,"GasArrow"))return;
   print("[VPRA012] HIT t="+Engine.SimTime()+" crate="+self+" arrow="+o+" arch="+VPRA012Arch(o)+" "+VPRA012State(self)+" owns="+VPRA012Owns(o)+"\n");
   if(VPRA012Meta(self)&&VPRA012Is(o,"RopeArrow"))Track(o);
   SetData("VPRA012LastHit",o);SetData("VPRA012LastHitAt",Engine.SimTime());
   SetOneShotTimer("VPRA012Post",0.05);
  }catch(e){print("[VPRA012] COLLISION ERROR "+self+" "+e+"\n");}
 }
 function OnTimer(){
  local n=message().name;
  if(n!="VPRA012Post"||!IsDataSet("VPRA012LastHit"))return;
  try{
   local o=GetData("VPRA012LastHit"),exists=Object.Exists(o);
   print("[VPRA012] POST t="+Engine.SimTime()+" crate="+self+" arrow="+o+" exists="+exists+" physical="+(exists?Physics.HasPhysics(o):false)+" owns="+(exists?VPRA012Owns(o):false)+" "+VPRA012State(self)+"\n");
  }catch(e){print("[VPRA012] POST ERROR "+self+" "+e+"\n");}
 }
}