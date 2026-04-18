# Photo Viewer Caching - Issue Notes

## Status: ✅ **Resolved**

**Last Updated:** 2026-04-18
**Resolved:** 2026-04-18

---

## Resolution

Fixed in `lib/features/gallery/presentation/pages/photo_viewer_page.dart`. The custom byte cache was working; the actual root cause was that **decode + GPU upload were never triggered during preload** — they happened lazily when the Image widget first painted, i.e. after the swipe. Flutter's 100 MB default `imageCache` plus no downscaling compounded the problem on rapid swipes.

**What fixed it:**

1. `_PhotoImageCache._loadAndCache` now `await`s `precacheImage(providerFor(mem, context), context)` after reading bytes — forcing decode + GPU upload during the seconds the user is still viewing the previous photo.
2. New `_PhotoImageCache.providerFor` wraps `MemoryImage` in `ResizeImage(width: screenWidth * devicePixelRatio)`. Preload and display use this same provider, so cache keys match and decoded textures are ~4× smaller on a typical phone.
3. `PaintingBinding.instance.imageCache.maximumSizeBytes = 300 << 20` in `_PhotoViewerPageState.initState` — holds ~36 downscaled frames so rapid swipes don't evict.
4. Display widget switched from `Image.memory(bytes)` to `Image(image: providerFor(mem, context))` so widget rebuilds reuse the precached GPU texture.

**Deferred (not needed to fix the complaint):** LRU bound on `_PhotoImageCache._cache`. Can revisit if long-session memory growth becomes a real problem.

**Reclassifying the old hypothesis:** the "GPU upload is unavoidably slow" framing was wrong — the upload is fast; we were just doing it at the wrong time. The fix required no platform channels, no native image libraries, and no raw `ui.Image` caching.

---

## Summary (original)

The photo viewer is slow when swiping - users see 1-3 seconds of black screen even when going back to recently viewed photos. We've done extensive debugging and narrowed down the cause.

---

## What We Tried (All Failed to Fix)

| Approach | What We Did | Result |
|----------|-------------|--------|
| **Original FileImage cache** | Stored `FileImage` providers in Map | Cache worked but re-decoding was slow |
| **precacheImage()** | Pre-decoded images using Flutter's ImageCache | No improvement |
| **MemoryImage bytes cache** | Read file bytes, create `MemoryImage`, store in our own Map | Cache HITs work, setState works, BUILD runs - but still 1-3s black screen |
| **Image.memory(bytes)** | Use decoded bytes directly instead of ImageProvider | Still slow |
| **Removed InteractiveViewer** | Simplified to just `Center(child: Image)` | Still slow |
| **PageView cacheExtent** | Tried to keep more pages alive | Flutter doesn't expose cacheExtent on PageView.builder |

---

## Debug Logs Analysis

**Key Finding:** The cache IS working correctly. Evidence:

```
[_CachedPhotoViewerItem] initImage START index=0
[_PhotoImageCache.get] path=..., cacheSize=4, found=true  ← CACHE HIT!
[_CachedPhotoViewerItem] initImage calling setState         ← Runs instantly
[_CachedPhotoViewerItem] initImage DONE index=0             ← Completes instantly
[_CachedPhotoViewerItem] BUILD index=0, hasImage=true      ← Widget builds
```

**The Problem:** Everything happens in milliseconds in our code, but users still see 1-3 seconds of black screen before the image appears.

---

## Root Cause Hypothesis

The delay is happening **AFTER our code completes** - during Flutter's rendering pipeline:

1. `MemoryImage` has decoded bytes in memory (3-4MB per photo)
2. `Image.memory(bytes)` triggers GPU texture upload
3. For a 1920x1080 image at 4 bytes/pixel = ~8MB of data to upload to GPU
4. **This GPU upload takes 1-3 seconds on some devices**

The issue is NOT caching - it's the **GPU texture upload** that happens every time a new widget is built, even with cached bytes.

---

## Current Implementation (2026-04-18)

### `_PhotoImageCache` - Our MemoryImage Cache
```dart
class _PhotoImageCache {
  static final Map<String, MemoryImage> _cache = {};
  static const int preloadRange = 3;

  static MemoryImage? get(String path) => _cache[path];

  static Future<void> preloadAdjacent(List<Photo> photos, int currentIndex, BuildContext context) async {
    // Loads N±3 photos in parallel as MemoryImage
    final indices = [currentIndex - 3, currentIndex - 1, currentIndex + 1, currentIndex + 3];
    for (final i in indices) {
      if (i >= 0 && i < photos.length && i != currentIndex) {
        final path = photos[i].path;
        if (!_cache.containsKey(path)) {
          futures.add(_loadAndCache(path));
        }
      }
    }
    await Future.wait(futures);
  }

  static Future<void> _loadAndCache(String path) async {
    final file = File(path);
    if (await file.exists()) {
      final bytes = await file.readAsBytes();
      _cache[path] = MemoryImage(bytes);
    }
  }
}
```

### `_CachedPhotoViewerItem` - Display Widget
```dart
class _CachedPhotoViewerItemState extends State<_CachedPhotoViewerItem> {
  MemoryImage? _memoryImage;

  Future<void> _initImage() async {
    final cached = _PhotoImageCache.get(widget.photo.path);
    if (cached != null) {
      _memoryImage = cached;
    } else {
      await _PhotoImageCache.loadPhoto(widget.photo.path);
      _memoryImage = _PhotoImageCache.get(widget.photo.path);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_memoryImage == null) {
      return Container(color: Colors.black);  // Black screen while loading
    }
    return Center(
      child: Image.memory(_memoryImage!.bytes, fit: BoxFit.contain),
    );
  }
}
```

---

## Next Steps to Investigate

### 1. **GPU Texture Caching**
- Flutter's `ImageCache` stores decoded `ui.Image` objects (GPU textures)
- Even with `MemoryImage(bytes)` in our cache, Flutter may be re-uploading to GPU
- Need to check if we can use `ImageCache.putIfAbsent()` directly with our bytes

### 2. **Downscale Images During Preload**
- Decode images at lower resolution (e.g., 1080p max) to reduce GPU upload time
- Use `ResizeImage.resizeIfNeeded()` before creating MemoryImage

### 3. **Raw GPU Texture Access**
- Investigate if we can cache the actual `ui.Image` (GPU texture) instead of just bytes
- This would avoid the decode + upload cycle entirely

### 4. **Keep PageView Pages Alive**
- The `cacheExtent` parameter isn't exposed on `PageView.builder`
- Try `PageView.custom()` or other approaches to keep more pages built

### 5. **Alternative: Use Native Image Caching**
- Platform channels to leverage Android's native image caching (Glide, Coil)
- May be needed because Flutter's image pipeline has limitations

---

## Files Modified During Debugging

- `lib/features/gallery/presentation/pages/photo_viewer_page.dart` - Main implementation
- `.opencode/issues/photo-viewer-caching.md` - This document

---

## Test Commands

```bash
# Run all tests
flutter test

# Run with coverage
flutter test --coverage

# Analyze specific file
flutter analyze lib/features/gallery/presentation/pages/photo_viewer_page.dart

# Run specific test
flutter test test/features/gallery/presentation/pages/photo_viewer_page_test.dart
```

---

## User Testing Notes

- **Device tested:** Real Android device (not emulator)
- **Photo sizes:** ~3-4MB JPEGs (3-4 million bytes each)
- **Photo resolution:** ~1920x1080 or similar
- **Behavior:** Black screen 1-3 seconds, then image appears instantly
- **Even back-swipes to just-viewed photos show the delay**
