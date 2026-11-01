import { chromium } from '@playwright/test';

const OUTPUT_DIR = '/Users/jason/DevEcoStudioProjects/MyApplication/design_output/screenshots';
const DESIGN_DIR = '/Users/jason/DevEcoStudioProjects/MyApplication/design_output';

const pages = [
  { name: 'P1_TestHome_Mobile',  file: 'P1_TestHome_Mobile.html',  width: 390, height: 844,  scale: 3 },
  { name: 'P2_Result_Mobile',    file: 'P2_Result_Mobile.html',    width: 390, height: 844,  scale: 3 },
  { name: 'P3_Profile_Mobile',   file: 'P3_Profile_Mobile.html',   width: 390, height: 844,  scale: 3 },
  { name: 'H1_SystemCard',       file: 'H1_SystemCard.html',       width: 390, height: 844,  scale: 3 },
  { name: 'H2_LightweightUI',    file: 'H2_LightweightUI.html',    width: 390, height: 844,  scale: 3 },
  { name: 'T1_Interview_Desktop',file: 'T1_Interview_Desktop.html',width: 1920,height: 1080, scale: 2 },
  { name: 'T2_Candidate_Desktop',file: 'T2_Candidate_Desktop.html',width: 1920,height: 1080, scale: 2 },
  { name: 'T3_Jobs_Desktop',     file: 'T3_Jobs_Desktop.html',     width: 1920,height: 1080, scale: 2 },
];

const browser = await chromium.launch({ headless: true });

for (const pageSpec of pages) {
  const context = await browser.newContext({
    viewport: { width: pageSpec.width, height: pageSpec.height },
    deviceScaleFactor: pageSpec.scale,
    colorScheme: 'dark',
  });
  
  const page = await context.newPage();
  const filePath = `file://${DESIGN_DIR}/${pageSpec.file}`;
  
  try {
    await page.goto(filePath, { waitUntil: 'networkidle', timeout: 15000 });
    // Wait for fonts to load
    await page.waitForTimeout(2000);
    
    const outPath = `${OUTPUT_DIR}/${pageSpec.name}.png`;
    await page.screenshot({ path: outPath, fullPage: false });
    console.log(`✅ ${pageSpec.name}.png`);
  } catch (e) {
    console.error(`❌ ${pageSpec.name}: ${e.message}`);
  }
  
  await context.close();
}

await browser.close();
console.log('\n🎉 All done!');
