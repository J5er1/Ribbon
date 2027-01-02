package app.readribbon.screens

import android.content.Intent
import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.FilterQuality
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import app.readribbon.app.Copy
import app.readribbon.core.Invite
import app.readribbon.design.Palette
import app.readribbon.design.RibbonType
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import com.google.zxing.qrcode.encoder.Encoder

/** Dark on light whatever the room wears: a camera needs the contrast. */
private val CodeInk = Color(0xFF14120D)
internal val CodePaper = Color(0xFFF3F0E6)

/**
 * The link, and the two ways it leaves the phone (A84): sent, or scanned off
 * this screen by somebody beside you. The invite sheet and the way in both
 * show this one.
 */
@Composable
internal fun InviteHandOut(
    invite: Invite,
    onHandedOut: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        SendTheInvite(invite, onHandedOut)
        Row(
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            InviteCode(link = invite.url())
            Text(
                text = Copy.SCAN_THE_INVITE,
                style = RibbonType.ui(16f),
                color = Palette.text,
                modifier = Modifier.widthIn(max = 150.dp),
            )
        }
    }
}

/**
 * SwiftUI's `ShareLink`, said in Android's terms: one plain-text intent
 * through the system chooser. The link is the whole item, exactly as it is
 * there — no subject, no preview title, nothing about the room.
 */
@Composable
private fun SendTheInvite(invite: Invite, onHandedOut: () -> Unit) {
    val context = LocalContext.current
    Text(
        text = Copy.SEND_THE_INVITE,
        style = RibbonType.ui(17f, FontWeight.Medium),
        color = Palette.ground,
        textAlign = TextAlign.Center,
        modifier = Modifier
            .clip(RoundedCornerShape(percent = 50))
            .background(Palette.chartreuse)
            .clickable(role = Role.Button) {
                val send = Intent(Intent.ACTION_SEND).apply {
                    type = "text/plain"
                    putExtra(Intent.EXTRA_TEXT, invite.url())
                }
                context.startActivity(Intent.createChooser(send, null))
                // The link is out now — which is a different thing from
                // having been minted, and the only thing S15's pending state
                // on the room is about.
                onHandedOut()
            }
            .sizeIn(minWidth = 44.dp, minHeight = 44.dp)
            .padding(horizontal = 28.dp, vertical = 13.dp),
    )
}

/** A link as a square for a camera, with the clear edge it needs to find it. */
@Composable
private fun InviteCode(link: String) {
    val code = remember(link) { drawCode(link) }
    Image(
        bitmap = code,
        contentDescription = Copy.INVITE_CODE_LABEL,
        filterQuality = FilterQuality.None,
        modifier = Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(CodePaper)
            .padding(14.dp)
            .size(120.dp),
    )
}

/** One pixel to a module; the screen makes it big without softening it. */
internal fun drawCode(link: String): ImageBitmap {
    val modules = Encoder.encode(link, ErrorCorrectionLevel.M).matrix
    val pixels = IntArray(modules.width * modules.height) { at ->
        val dark = modules.get(at % modules.width, at / modules.width).toInt() == 1
        (if (dark) CodeInk else CodePaper).toArgb()
    }
    return Bitmap.createBitmap(pixels, modules.width, modules.height, Bitmap.Config.ARGB_8888)
        .asImageBitmap()
}
