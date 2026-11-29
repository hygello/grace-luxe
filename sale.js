/* CHRISTMAS SALE ADD-ON: START */
(()=>{"use strict";
const $=s=>document.querySelector(s),esc=v=>String(v??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
let campaign=null,ticker=null,navLink=null,section=null,timer=null,refreshTimer=null;
const dateLabel=d=>new Intl.DateTimeFormat("en-NG",{day:"numeric",month:"short",year:"numeric"}).format(d);
function live(){let n=Date.now();return !!campaign&&n>=Date.parse(campaign.starts_at)&&n<=Date.parse(campaign.ends_at)}
function buildTicker(){let header=$("header"),nav=$(".nav");if(!header||!nav)return;
 if(!ticker){ticker=document.createElement("a");ticker.className="xsale-ticker";ticker.href="#christmas";ticker.setAttribute("aria-label","Christmas Sales");header.insertBefore(ticker,nav)}
 let start=new Date(campaign.starts_at),end=new Date(campaign.ends_at),line=[campaign.title,campaign.tagline,dateLabel(start)+" – "+dateLabel(end),"Shop the Christmas edit"].filter(Boolean).join(" · ");
 ticker.innerHTML='<div class="xsale-ticker-track">'+Array.from({length:8},()=>'<span>'+esc(line)+'</span>').join("")+'</div>';
 if(!navLink){navLink=document.createElement("a");navLink.className="m xsale-navlink";navLink.href="#christmas";navLink.textContent="Christmas Sales";let shop=nav.querySelector('a[href="#shop"]');if(shop)shop.before(navLink);else nav.append(navLink)}
}
function buildSection(){if(section)return;section=document.createElement("section");section.className="xsale-section";section.id="christmas";section.hidden=true;
 section.innerHTML='<div class="xsale-wrap"><div class="xsale-poster" id="xsalePoster"></div><div class="xsale-content"><div class="xsale-kick" id="xsaleKick"></div><h2 class="xsale-title" id="xsaleTitle"></h2><p class="xsale-description" id="xsaleDescription"></p><div class="xsale-meta"><div><div class="xsale-meta-label">Sale dates</div><div class="xsale-dates" id="xsaleDates"></div></div><div><div class="xsale-meta-label" id="xsaleCountdownLabel">Sale starts in</div><div class="xsale-countdown"><div><b id="xsaleDays">00</b><span>Days</span></div><div><b id="xsaleHours">00</b><span>Hours</span></div><div><b id="xsaleMinutes">00</b><span>Minutes</span></div><div><b id="xsaleSeconds">00</b><span>Seconds</span></div></div></div></div><a class="btn gold" href="#christmasSaleBlock">Shop sale collection</a></div></div>';
 let anchor=$("#stageTrack")||$(".stage-track")||$(".stage");if(anchor)anchor.after(section);else $("main")?.prepend(section);
}
function tick(){if(!campaign||!section)return;let now=Date.now(),start=Date.parse(campaign.starts_at),end=Date.parse(campaign.ends_at);if(now>end){section.hidden=true;if(ticker)ticker.hidden=true;if(navLink)navLink.hidden=true;clearInterval(timer);return}
 let target=now<start?start:end,diff=Math.max(0,target-now),days=Math.floor(diff/86400000),hours=Math.floor(diff/3600000)%24,minutes=Math.floor(diff/60000)%60,seconds=Math.floor(diff/1000)%60;
 const set=(id,n)=>{let el=$("#"+id);if(el)el.textContent=String(n).padStart(2,"0")};set("xsaleDays",days);set("xsaleHours",hours);set("xsaleMinutes",minutes);set("xsaleSeconds",seconds);
 let label=$("#xsaleCountdownLabel");if(label)label.textContent=now<start?"Sale starts in":"Sale ends in";
}
function hide(){campaign=null;if(ticker){ticker.remove();ticker=null}if(navLink){navLink.remove();navLink=null}if(section)section.hidden=true;document.body.classList.remove("xsale-enabled");clearInterval(timer)}
async function load(){let db=window.__GLSaleBridge?.db;if(!db)return;try{let {data,error}=await db.from("christmas_sales").select("*").eq("slot","christmas").eq("enabled",true).maybeSingle();if(error||!data||!data.starts_at||!data.ends_at||Date.parse(data.ends_at)<=Date.now()||Date.parse(data.ends_at)<=Date.parse(data.starts_at)){hide();return}
 campaign=data;document.body.classList.add("xsale-enabled");buildTicker();buildSection();
 let poster=$("#xsalePoster");poster.innerHTML=data.banner_url?'<img src="'+esc(data.banner_url)+'" alt="'+esc(data.title)+' poster">':'';
 $("#xsaleKick").textContent=data.tagline||"A limited Christmas edit";$("#xsaleTitle").textContent=data.title||"Christmas Sales";$("#xsaleDescription").textContent=data.tagline||"Discover selected Grace Luxe pieces at special Christmas prices.";
 $("#xsaleDates").textContent=dateLabel(new Date(data.starts_at))+" – "+dateLabel(new Date(data.ends_at));section.hidden=false;clearInterval(timer);tick();timer=setInterval(tick,1000);
 }catch(e){console.error("Christmas sale campaign:",e);hide()}}
document.addEventListener("DOMContentLoaded",()=>{load();refreshTimer=setInterval(load,60000)});
window.addEventListener("focus",load);window.addEventListener("gl:christmas-sale-ready",load);
window.__GLRefreshChristmasSaleCampaign=load;
})();
/* CHRISTMAS SALE ADD-ON: END */
