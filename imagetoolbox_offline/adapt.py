"""Apply the first restricted FOSS build patch to the pinned upstream source."""
from pathlib import Path
import sys
import re

src=Path(sys.argv[1]).resolve()
def change(path, old, new):
    p=src/path
    data=p.read_text()
    if data.count(old)!=1:
        raise RuntimeError(f"Expected one match in {path}: {old[:120]}")
    p.write_text(data.replace(old,new,1))

nav="core/ui/src/main/kotlin/com/t8rin/imagetoolbox/core/ui/utils/navigation/Screen.kt"
# A whitelist of existing tools; settings and navigation home stay accessible.
change(nav,"    val isBetaFeature: Boolean by lazy { isBetaFeature() }", """    // Fotedit: restrict the exposed tools while retaining upstream implementation.
    val foteditAllowed: Boolean
        get() = when (this) {
            is Main, is Settings, is SingleEdit, is ResizeAndConvert,
            is Crop, is Filter, is Draw, is ImagePreview,
            is ImageStitching, is PickColorFromImage, is PaletteTools,
            is Compare, is GradientMaker, is FormatConversion,
            is ImageStacking, is CollageMaker, is MarkupLayers,
            is Curves, is ImageCutter, is Gallery,
            is LibrariesInfo, is LibraryDetails -> true
            else -> false
        }

    val isBetaFeature: Boolean by lazy { isBetaFeature() }""")
filtered="feature/main/src/main/java/com/t8rin/imagetoolbox/feature/main/presentation/components/FilteredScreenListFor.kt"
change(filtered,"}.let { screens ->","}.let { allScreens ->\n                val screens = allScreens.filter { it.foteditAllowed }")
root="feature/root/src/main/java/com/t8rin/imagetoolbox/feature/root/presentation/screenLogic/RootComponent.kt"
for name in ("navigateTo","replaceTo","navigateToNew"):
    old=f"    fun {name}(screen: Screen) {{"
    change(root,old,old+"\n        if (!screen.foteditAllowed) return")
change(root,"state.appOpenCount % 6 == 0 && state.appOpenCount != 0 && !state.isTelegramGroupOpened","false")
change(root,"_showGithubReviewDialog.update { true }","_showGithubReviewDialog.update { false }")
p=src/root
data=p.read_text()
start=data.index("        if (settingsState.appOpenCount < 2 && !isNewRequest) return", data.index("    fun tryGetUpdate("))
end=data.index("\n    private suspend fun checkForUpdates(",start)
data=data[:start]+"        // Fotedit offline: no update requests.\n        _isUpdateAvailable.value = false\n        _showUpdateDialog.value = false\n    }\n"+data[end:]
p.write_text(data)
gradle="app/build.gradle.kts"
change(gradle,'applicationId = "ru.tech.imageresizershrinker"','applicationId = "com.fotedit.imagetoolbox"')
change(gradle,'resValue("string", "app_launcher_name", "Image Toolbox")','resValue("string", "app_launcher_name", "Fotedit Toolbox")')
change(gradle,'resValue("string", "file_provider", "com.t8rin.imagetoolbox.fileprovider")','resValue("string", "file_provider", "com.fotedit.imagetoolbox.fileprovider")')
# Keep the original legal attribution and avoid claiming that hiding tools removes their binaries.
print("Fotedit restricted navigation and app identity configured. Unreviewed modules remain compiled.")
