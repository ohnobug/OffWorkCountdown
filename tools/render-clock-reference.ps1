param([string]$OutputDirectory='lib\clock-design-parity', [string]$Context='library')
$ErrorActionPreference='Stop'
if($Context -notin @('library','configuration')){throw 'Context must be library or configuration.'}
$root=Split-Path -Parent $PSScriptRoot
$output=Join-Path $root $OutputDirectory
New-Item -ItemType Directory -Force -Path $output | Out-Null
$html=[IO.File]::ReadAllText((Join-Path $root 'reference\desktop-tools-v16.html'))
# Freeze only the fixture clock. All clock markup, palette, SVG and CSS remain
# the final reference's own visual()/roundFace()/dial() implementations.
$freeze=@'
<script>const RealDate=Date;Date=class extends RealDate{constructor(...a){super(...(a.length?a:['2026-12-03T08:30:15Z']))}static now(){return new RealDate('2026-12-03T08:30:15Z').getTime()}};</script>
'@
$html=[regex]::new('<script>').Replace($html,($freeze+'<script>'),1)
$isConfig=$Context -eq 'configuration'
$w=if($isConfig){186}else{171};$h=if($isConfig){158}else{112}
$width=6*($w+10);$height=6*($h+20)
$class=if($isConfig){'clockconfig'}else{'fixture'}
$open=if($isConfig){'<div id="clockPreview" style="width:186px;height:158px;display:grid;place-items:center">'}else{''}
$close=if($isConfig){'</div>'}else{''}
$html+=@"
<script>
page=-1;document.documentElement.style.cssText='margin:0;padding:0;width:${width}px;height:${height}px';
document.body.style.cssText='margin:0;padding:0;width:${width}px;height:${height}px;display:block;background:white;overflow:hidden';
document.body.innerHTML='<div id="fixtures"></div>';let fixture='';
for(let i=0;i<36;i++){
 cfg(i).zone='Asia/Shanghai';
 fixture+='<div style="position:absolute;left:'+(i%6*($w+10))+'px;top:'+(Math.floor(i/6)*($h+20))+'px;width:'+($w+10)+'px;height:'+($h+20)+'px">'+
 '<div style="position:absolute;left:5px;top:3px;font:10px Segoe UI">'+i+' '+styles[i][1]+'</div>'+
 '<div class="$class" style="position:absolute;left:5px;top:20px;width:${w}px;height:${h}px;display:flex;align-items:center">'+
 '$open'+visual(i)+'$close</div></div>';
}
document.getElementById('fixtures').innerHTML=fixture;
</script><style>#fixtures .clockface{width:${w}px;flex-shrink:0}body{font-family:'Segoe UI','Microsoft YaHei',sans-serif}</style>
"@
$fixturePath=Join-Path $output "reference-$Context-36.html"
[IO.File]::WriteAllText($fixturePath,$html,[Text.UTF8Encoding]::new($false))
$edge='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$screenshot=Join-Path $output "reference-$Context-36.png"
$args=@('--headless','--disable-gpu','--no-first-run',"--user-data-dir=$output\edge-$Context", "--window-size=$width,$height",'--force-device-scale-factor=1','--run-all-compositor-stages-before-draw','--virtual-time-budget=100',"--screenshot=$screenshot",([Uri]$fixturePath).AbsoluteUri)
$process=Start-Process -FilePath $edge -ArgumentList $args -WindowStyle Hidden -PassThru -RedirectStandardError (Join-Path $output "edge-$Context.log")
$process.WaitForExit()
Write-Output $screenshot
