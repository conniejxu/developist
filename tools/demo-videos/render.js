// usage: node render.js spec.json store|ad out.mp4 [--stills t1,t2,...]
const {chromium}=require('playwright');const {spawn}=require('child_process');const fs=require('fs');const path=require('path');
(async()=>{
  const [specPath,mode,out]=process.argv.slice(2);
  const stillsArg=process.argv.indexOf('--stills');
  const spec=JSON.parse(fs.readFileSync(specPath,'utf8'));
  const base=path.dirname(path.resolve(specPath));
  const fix=p=>p.startsWith('/')?'file://'+p:'file://'+path.join(base,p);
  spec.icon=fix(spec.icon);spec.scenes.forEach(s=>{if(s.cap!==undefined&&s.pill===undefined)s.pill=s.cap.replace(/<[^>]+>/g,'')});spec.scenes.forEach(s=>s.img=fix(s.img));
  const browser=await chromium.launch({args:['--allow-file-access-from-files']});
  const page=await browser.newPage({viewport:{width:1080,height:1920},deviceScaleFactor:1});
  await page.goto('file://'+path.join(__dirname,'stage.html'));
  await page.evaluate(([s,m])=>{window.SPEC=s;window.MODE=m},[spec,mode]);
  const info=await page.evaluate(()=>init());
  const clip={x:0,y:0,width:info.W,height:info.H};
  if(stillsArg>0){
    const ts=process.argv[stillsArg+1].split(',').map(Number);
    for(const t of ts){await page.evaluate(t=>render(t),t);await page.screenshot({path:out.replace('.png',`-${t}.png`),clip});}
    await browser.close();return;
  }
  const fps=30,n=Math.round(info.total*fps);
  const ff=spawn('ffmpeg',['-y','-loglevel','error','-f','image2pipe','-framerate',String(fps),'-c:v','mjpeg','-i','-',
    '-f','lavfi','-i','anullsrc=channel_layout=stereo:sample_rate=48000',
    '-map','0:v','-map','1:a','-shortest','-c:v','libx264','-profile:v','high','-level','4.0','-pix_fmt','yuv420p','-preset','slow','-crf','17',
    '-r','30','-c:a','aac','-b:a','256k','-movflags','+faststart',out],{stdio:['pipe','inherit','inherit']});
  for(let i=0;i<n;i++){
    await page.evaluate(t=>render(t),i/fps);
    const buf=await page.screenshot({type:'jpeg',quality:94,clip});
    if(!ff.stdin.write(buf))await new Promise(r=>ff.stdin.once('drain',r));
  }
  ff.stdin.end();await new Promise(r=>ff.on('close',r));await browser.close();
  console.log('wrote',out,n,'frames',info.total.toFixed(1)+'s');
})();
