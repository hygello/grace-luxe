/* CHRISTMAS SALE ADD-ON: START */
(function(){
"use strict";
const SALE_ENABLED=true;
const KEY="christmas_sale";
const bridge=()=>window.__GLSaleBridge;
let config=null,productIds=[],timer=null,section=null,ticker=null,navLink=null,lastLive=null;
const esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
const fmt=n=>"₦"+Number(n||0).toLocaleString("en-NG");
const dateLabel=d=>new Intl.DateTimeFormat("en-NG",{day:"numeric",month:"short",year:"numeric"}).format(d);
const safeUrl=value=>{try{const u=new URL(String(value||""),location.href);return /^https?:$/.test(u.protocol)?u.href:""}catch(e){return ""}};
function live(){const n=Date.now();return !!config&&n>=config.startMs&&n<=config.endMs}
function resetCartIfNeeded(){
 const b=bridge();if(!b)return;
 const cart=b.getCart();let changed=false;
 cart.forEach(item=>{
  if(!item.christmas_sale)return;
  const p=b.getProduct(item.id);
  if(!live()||!p||!productIds.includes(String(item.id))){
   if(p)item.price=b.getBasePrice(p,item.s,item.c||"");
   delete item.christmas_sale;changed=true;
  }else{
   const base=b.getBasePrice(p,item.s,item.c||"");
   const price=Math.round(base*(1-Number(config.discount_percent)/100));
   if(Number(item.price)!==price){item.price=price;changed=true}
  }
 });
 if(changed){b.saveCart();if(b.isSheetOpen())b.showBag()}
}
function buildTicker(){
 const header=document.querySelector("header"),nav=document.querySelector(".nav");
 if(!header||!nav)return;
 if(!ticker){
  ticker=document.createElement("a");ticker.className="xsale-ticker";ticker.href="#christmas";ticker.setAttribute("aria-label","Christmas Sales");
  header.before(ticker);
 }
 const line=config.ticker_text||((config.title||"Christmas Sales")+" · "+dateLabel(config.startDate)+" – "+dateLabel(config.endDate)+" · Shop the Christmas edit");
 ticker.innerHTML='<div class="xsale-ticker-track">'+Array.from({length:8},()=>'<span>'+esc(line)+'</span>').join("")+'</div>';
 if(!navLink){
  navLink=document.createElement("a");navLink.className="m xsale-navlink";navLink.href="#christmas";navLink.textContent="Christmas Sales";
  const shop=nav.querySelector('a[href="#shop"]');if(shop)shop.before(navLink);else nav.append(navLink);
 }
}
function buildSection(){
 if(section)return;
 section=document.createElement("section");section.className="xsale-section";section.id="christmas";section.hidden=true;
 section.innerHTML='<div class="xsale-wrap"><div class="xsale-poster" id="xsalePoster"></div><div class="xsale-content"><div class="xsale-kick" id="xsaleKick"></div><h2 class="xsale-title" id="xsaleTitle"></h2><p class="xsale-description" id="xsaleDescription"></p><div class="xsale-meta"><div><div class="xsale-meta-label">Sale dates</div><div class="xsale-dates" id="xsaleDates"></div></div><div><div class="xsale-meta-label" id="xsaleCountdownLabel">Sale starts in</div><div class="xsale-countdown"><div><b id="xsaleDays">00</b><span>Days</span></div><div><b id="xsaleHours">00</b><span>Hours</span></div><div><b id="xsaleMinutes">00</b><span>Minutes</span></div><div><b id="xsaleSeconds">00</b><span>Seconds</span></div></div></div></div><div class="xsale-grid" id="xsaleGrid"></div></div></div>';
 const anchor=document.querySelector("#stageTrack")||document.querySelector(".stage-track")||document.querySelector(".stage");
 if(anchor)anchor.after(section);else document.querySelector("main")?.prepend(section);
}
function basePrice(p){return Number(p?.sale_price??p?.price??0)}
function productMedia(p){
 const m=Array.isArray(p.media)?p.media[0]:null;if(!m||!safeUrl(m.url))return '<div class="xsale-card-media"></div>';
 return m.type==="video"?'<div class="xsale-card-media"><video src="'+esc(safeUrl(m.url))+'" muted playsinline preload="metadata"></video></div>':'<div class="xsale-card-media"><img src="'+esc(safeUrl(m.url))+'" alt="'+esc(p.name)+'" loading="lazy"></div>';
}
function renderCards(){
 if(!section||!config)return;
 const b=bridge(),all=b?.getProducts()||[],selected=all.filter(p=>productIds.includes(String(p.id)));
 const active=live();
 const grid=section.querySelector("#xsaleGrid");
 if(!selected.length){grid.innerHTML='<p class="xsale-empty">The selected sale collection will appear here once products finish loading.</p>';return}
 grid.innerHTML=selected.map(p=>{
  const base=basePrice(p),sale=Math.round(base*(1-Number(config.discount_percent)/100));
  const price=active?'<span class="xsale-was">'+fmt(base)+'</span><span class="xsale-now">'+fmt(sale)+'</span>':'<span class="xsale-coming">Sale price revealed when the sale begins</span>';
  return '<button type="button" class="xsale-card" data-xsale-product="'+esc(p.id)+'" '+(active?'':'disabled')+'><div class="xsale-card-media-wrap">'+productMedia(p).replace('class="xsale-card-media"','class="xsale-card-media"')+'<span class="xsale-badge">'+(active?'-'+Number(config.discount_percent)+'%':'Coming soon')+'</span></div><div class="xsale-card-meta"><span class="xsale-card-name">'+esc(p.name)+'</span><span class="xsale-card-price">'+price+'</span></div></button>';
 }).join("");
}
function tick(){
 if(!config)return;
 const now=Date.now();
 if(now>config.endMs){if(section)section.hidden=true;if(ticker)ticker.hidden=true;if(navLink)navLink.hidden=true;resetCartIfNeeded();clearInterval(timer);return}
 const target=now<config.startMs?config.startMs:config.endMs;
 const diff=Math.max(0,target-now),days=Math.floor(diff/86400000),hours=Math.floor(diff/3600000)%24,minutes=Math.floor(diff/60000)%60,seconds=Math.floor(diff/1000)%60;
 const set=(id,n)=>{const el=section?.querySelector("#"+id);if(el)el.textContent=String(n).padStart(2,"0")};
 set("xsaleDays",days);set("xsaleHours",hours);set("xsaleMinutes",minutes);set("xsaleSeconds",seconds);
 const label=section?.querySelector("#xsaleCountdownLabel");if(label)label.textContent=now<config.startMs?"Sale starts in":"Sale ends in";
 const active=live();if(active!==lastLive){lastLive=active;renderCards()}
 resetCartIfNeeded();
}
function hide(){
 if(section)section.hidden=true;if(ticker)ticker.remove();if(navLink)navLink.remove();
 document.body.classList.remove("xsale-enabled");clearInterval(timer);
 resetCartIfNeeded();
}
async function load(){
 const b=bridge();if(!SALE_ENABLED||!b?.db){hide();return}
 try{
  const {data,error}=await b.db.from("content_blocks").select("key,title,body,active").eq("key",KEY).eq("active",true).maybeSingle();
  if(error||!data){hide();return}
  const cfg=JSON.parse(data.body||"{}");
  const startMs=Date.parse(cfg.start_at),endMs=Date.parse(cfg.end_at),poster=safeUrl(cfg.poster_url);
  const ids=Array.isArray(cfg.product_ids)?cfg.product_ids.map(String):[];
  const pct=Number(cfg.discount_percent);
  if(cfg.enabled!==true||!data.title||!poster||!Number.isFinite(startMs)||!Number.isFinite(endMs)||endMs<=startMs||pct<=0||pct>=100||!ids.length||Date.now()>endMs){hide();return}
  config={...cfg,title:data.title,poster_url:poster,startMs,endMs,startDate:new Date(startMs),endDate:new Date(endMs),discount_percent:pct};
  productIds=ids;document.body.classList.add("xsale-enabled");
  buildTicker();buildSection();
  const posterEl=section.querySelector("#xsalePoster");
  posterEl.innerHTML='<img src="'+esc(poster)+'" alt="'+esc(config.title)+' poster">';
  section.querySelector("#xsaleKick").textContent=config.eyebrow||"A limited Christmas edit";
  section.querySelector("#xsaleTitle").textContent=config.title;
  section.querySelector("#xsaleDescription").textContent=config.description||"Discover selected Grace Luxe pieces at special Christmas prices.";
  section.querySelector("#xsaleDates").textContent=dateLabel(config.startDate)+" – "+dateLabel(config.endDate);
  section.hidden=false;
  renderCards();
  if(!section.dataset.bound){
   section.dataset.bound="1";
   section.addEventListener("click",e=>{
    const card=e.target.closest("[data-xsale-product]");if(!card||!live())return;
    const id=card.dataset.xsaleProduct;
    window.__GLSaleProductId=String(id);
    const current=bridge();if(current?.getProduct(id))window.openProduct(id);
   });
  }
  window.addEventListener("gl:products-ready",renderCards);
  document.addEventListener("click",e=>{if(e.target.closest("#grid .card")||e.target.closest("#bagbtn")||e.target.closest("#scrim")||e.target.closest(".slide")||e.target.closest("#cadd")||e.target.closest("#cview"))window.__GLSaleProductId=null},true);
  tick();timer=setInterval(tick,1000);
 }catch(e){hide()}
}
function installProductPopupIntegration(){
 const b=bridge(),sheet=document.querySelector("#sheet");
 if(!b||!sheet||!window.openProduct)return;
 const originalOpen=window.openProduct;
 window.openProduct=function(id,sizeChoice=null,colorChoice=null){
  const result=originalOpen.call(this,id,sizeChoice,colorChoice);
  const saleMode=window.__GLSaleProductId===String(id)&&live();
  if(!saleMode)return result;
  const p=b.getProduct(id);if(!p)return result;
  const base=b.getBasePrice(p,window.selectedProductSize,window.selectedProductColor||"");
  const price=Math.round(base*(1-Number(config.discount_percent)/100));
  const priceBox=sheet.querySelector(".sb h4 + div");
  if(priceBox){priceBox.className="xsale-popup-price";priceBox.innerHTML="<del>"+fmt(base)+"</del><strong>"+fmt(price)+"</strong><span>"+Number(config.discount_percent)+"% off</span>"}
  const add=sheet.querySelector('[data-act="add"]');if(add)add.dataset.xsale="true";
  return result;
 };
 const originalClick=sheet.onclick;
 sheet.onclick=function(e){
  const add=e.target.closest('button[data-act="add"][data-xsale="true"]');
  if(add){
   e.preventDefault();
   if(!live()){const err=sheet.querySelector("#prodErr");if(err)err.textContent="The Christmas sale is not active.";return}
   const id=add.dataset.id,p=b.getProduct(id),size=window.selectedProductSize,color=window.selectedProductColor||"",qty=Number(sheet.querySelector("#qty")?.value||0);
   if(!p){const err=sheet.querySelector("#prodErr");if(err)err.textContent="This product is no longer available.";return}
   const base=b.getBasePrice(p,size,color),price=Math.round(base*(1-Number(config.discount_percent)/100));
   const result=b.addSaleItem(id,size,color,qty,price);
   if(!result.ok){const err=sheet.querySelector("#prodErr");if(err)err.textContent=result.error;return}
   window.__GLSaleProductId=null;return;
  }
  const action=e.target.closest("button")?.dataset.act;
  if(action==="close"||action==="bag"||action==="checkout")window.__GLSaleProductId=null;
  if(typeof originalClick==="function")return originalClick.call(this,e);
 };
}
function boot(){
 const b=bridge();if(!b)return;
 installProductPopupIntegration();
 load();
}
if(document.readyState==="loading")document.addEventListener("DOMContentLoaded",boot,{once:true});else boot();
})();
/* CHRISTMAS SALE ADD-ON: END */