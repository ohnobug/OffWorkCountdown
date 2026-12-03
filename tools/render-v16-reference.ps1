param([string]$OutputDirectory = 'lib\design-parity\reference')
$ErrorActionPreference='Stop'
$projectRoot=Split-Path -Parent $PSScriptRoot
$referenceRoot=Join-Path $projectRoot $OutputDirectory
New-Item -ItemType Directory -Path $referenceRoot -Force | Out-Null
$html=Get-Content -LiteralPath (Join-Path $projectRoot 'reference\desktop-tools-v16.html') -Raw -Encoding UTF8
$browserPath='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$pages=@(0,1,2,3,4,9,8,5,6,7)
for($pageIndex=0;$pageIndex -lt $pages.Count;$pageIndex++) {
    $fixturePath=Join-Path $referenceRoot "page-$pageIndex.html"
    # The authoritative DOM remains unchanged. Only choose its own navigation
    # entry, at a fixed test viewport, after the final prototype override layer.
    $fixture=$html+"<script>render($($pages[$pageIndex]));</script>"+@'
<script>
const origin=document.querySelector('.window').getBoundingClientRect();
const nodes=[...document.querySelectorAll('.window *')].filter(e=>e instanceof HTMLElement && e.offsetWidth && e.offsetHeight && !['SCRIPT','STYLE'].includes(e.tagName));
const geometry=nodes.map(e=>{let r=e.getBoundingClientRect(),s=getComputedStyle(e);return {tag:e.tagName,cls:e.className,id:e.id,text:e.childElementCount?'':e.innerText,value:e.value,x:r.x-origin.x,y:r.y-origin.y,width:r.width,height:r.height,font:s.fontFamily,fontSize:s.fontSize,lineHeight:s.lineHeight,color:s.color,background:s.backgroundColor,borderRadius:s.borderRadius}});
const data=document.createElement('script');data.type='application/json';data.id='reference-geometry';data.textContent=JSON.stringify(geometry);document.body.append(data);
</script>
'@
    [IO.File]::WriteAllText($fixturePath,$fixture,[Text.UTF8Encoding]::new($false))
    $screenshotPath=Join-Path $referenceRoot "page-$pageIndex.png"
    $profilePath=Join-Path $referenceRoot "edge-profile-$pageIndex"
    $arguments=@('--headless','--disable-gpu','--no-first-run',"--user-data-dir=$profilePath",'--window-size=960,720','--force-device-scale-factor=1','--run-all-compositor-stages-before-draw','--virtual-time-budget=1000','--dump-dom',"--screenshot=$screenshotPath",([Uri]$fixturePath).AbsoluteUri)
    $process=Start-Process -FilePath $browserPath -ArgumentList $arguments -WindowStyle Hidden -PassThru -RedirectStandardError (Join-Path $referenceRoot "edge-$pageIndex.log") -RedirectStandardOutput (Join-Path $referenceRoot "page-$pageIndex-dom.html")
    $process.WaitForExit()
    if(!(Test-Path -LiteralPath $screenshotPath)){throw "Reference screenshot $pageIndex was not generated."}
    Write-Output "Rendered reference page $pageIndex"
}
