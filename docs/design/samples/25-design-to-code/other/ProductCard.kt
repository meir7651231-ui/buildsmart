// Jetpack Compose — same card (NOT compiled here: no Android SDK in the container)
@Composable
fun ProductCard(name: String, brand: String, price: String, stock: String, onAdd: () -> Unit) {
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
        Row(
            Modifier.border(1.dp, Color(0xFFE9E2D9), RoundedCornerShape(20.dp)).padding(12.dp),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Box(Modifier.size(72.dp).background(Color(0xFFC9C2B6), RoundedCornerShape(12.dp)))
            Column(Modifier.weight(1f)) {
                Text(name, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                Text("$brand · $stock", color = Color(0xFF6E655B), fontSize = 13.sp)
                Text(price, fontWeight = FontWeight.ExtraBold, fontSize = 18.sp)
            }
            FilledIconButton(onClick = onAdd, modifier = Modifier.size(44.dp),
                colors = IconButtonDefaults.filledIconButtonColors(containerColor = Color(0xFFF26B1D))) {
                Icon(Icons.Default.Add, contentDescription = "הוסף לסל", tint = Color.White)
            }
        }
    }
}
