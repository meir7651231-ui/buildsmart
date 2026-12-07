// Code → design: Figma plugin script that DRAWS the same card on a Figma canvas.
// Run in Figma › Plugins › Development › "New plugin…" (needs the Figma desktop app — NOT run here).
(async () => {
  await figma.loadFontAsync({ family: "Heebo", style: "Bold" });
  await figma.loadFontAsync({ family: "Heebo", style: "Regular" });
  const hex = h => ({ r: parseInt(h.slice(1,3),16)/255, g: parseInt(h.slice(3,5),16)/255, b: parseInt(h.slice(5,7),16)/255 });
  const card = figma.createFrame();
  card.name = "ProductCard"; card.layoutMode = "HORIZONTAL"; card.itemSpacing = 12;
  card.paddingTop = card.paddingBottom = card.paddingLeft = card.paddingRight = 12;
  card.cornerRadius = 20; card.strokes = [{ type: "SOLID", color: hex("#E9E2D9") }];
  card.counterAxisAlignItems = "CENTER"; card.primaryAxisSizingMode = "AUTO";
  const btn = figma.createFrame(); btn.resize(44, 44); btn.cornerRadius = 12; btn.fills = [{ type: "SOLID", color: hex("#F26B1D") }];
  const col = figma.createFrame(); col.layoutMode = "VERTICAL"; col.fills = []; col.itemSpacing = 2;
  for (const [t, s, st, c] of [["מלט פורטלנד 25 ק״ג",16,"Bold","#1A1A1A"],["נשר · במלאי",13,"Regular","#6E655B"],["₪32.90",18,"Bold","#1A1A1A"]]) {
    const tx = figma.createText(); tx.fontName = { family: "Heebo", style: st }; tx.characters = t; tx.fontSize = s;
    tx.fills = [{ type: "SOLID", color: hex(c) }]; tx.textAlignHorizontal = "RIGHT"; col.appendChild(tx);
  }
  const img = figma.createRectangle(); img.resize(72, 72); img.cornerRadius = 12; img.fills = [{ type: "SOLID", color: hex("#C9C2B6") }];
  card.appendChild(btn); card.appendChild(col); card.appendChild(img);   // visual RTL order
  figma.currentPage.appendChild(card); figma.viewport.scrollAndZoomIntoView([card]); figma.closePlugin();
})();
