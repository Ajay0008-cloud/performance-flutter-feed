# Flutter Take-Home Assignment: Performance Verification & Architecture Guide

This guide outlines how to verify the performance optimizations implemented in the application using **Flutter DevTools**, and documents the key architectural decisions and assumptions made to satisfy the take-home requirements.

---

## 1. Verifying GPU Performance (`RepaintBoundary`)

To verify that the custom BoxShadow and clipping math are not being re-rasterized on every frame during scrolling, use **Flutter DevTools**:

### Steps to Verify
1. **Launch DevTools:**
   Run your app in Profile or Debug mode, and open Flutter DevTools in your browser.
2. **Open the Flutter Inspector:**
   Navigate to the **Flutter Inspector** panel.
3. **Toggle "Highlight Repaints":**
   Click the **Highlight Repaints** button in the DevTools toolbar (or toggle the overlay directly).
4. **Observe the Feed Scroll:**
   * Scroll down the infinite feed list.
   * **What to look for:** Newly loaded cards entering the viewport will flash with a colored border once (indicating their initial paint step).
   * **The Proof:** As you continue scrolling, cards already visible on the screen **will not flash** or change border colors. This proves that Flutter is using the pre-cached raster layer directly from the GPU cache, rather than executing expensive shadow-blur math for every single scroll frame.

---

## 2. Verifying Memory Optimization (`cacheWidth`/`cacheHeight`)

To confirm that the decoded image footprint in RAM matches the downsampled boundary rather than the source image's native resolution, check the DevTools **Memory** and **Inspector** panels:

### Method A: Using Flutter Inspector (Easiest)
1. In the **Flutter Inspector**, select any active `Image` widget inside a `PostCard`.
2. Look at the **Widget Details Tree** or the properties pane on the right.
3. **Observe the Image dimensions:**
   * It will display the **Render size** (e.g., `350 x 260` logical pixels) and the **Decoded size** (which will read exactly `600` width).
   * If `cacheWidth` were not set, the Decoded size would show the native image size (e.g., `3000 x 3000`).

### Method B: Using the Memory Profiler Heap Snapshot
1. Navigate to the **Memory** panel in DevTools.
2. Select **Allocation Profile** or click **Take Snapshot**.
3. Filter or search for `ui.Image` (the Dart object backing the native Engine image buffer).
4. **Look at the Retained Size:**
   * A 3000x3000px uncompressed RGBA bitmap occupies **$3000 \times 3000 \times 4 \text{ bytes} \approx 36 \text{ MB}$** of RAM.
   * A downsampled 600px width thumbnail (with 1:1 aspect ratio) occupies **$600 \times 600 \times 4 \text{ bytes} \approx 1.44 \text{ MB}$** of RAM.
   * Compare the `ui.Image` instances in the heap snapshot; you will see their size matches the $\approx 1.4 \text{ MB}$ budget rather than the $36 \text{ MB}$ footprint.

---

## 3. Architecture & Edge-Case Handling Decisions

Here are the key design choices made to satisfy the technical requirements:

| Feature / Metric | Implementation Choice | Rationale |
| :--- | :--- | :--- |
| **Riverpod State Shape** | Unified Riverpod 3.0 Notifiers | We updated the provider declarations to use the brand-new Riverpod 3.0 Notifier syntax (`NotifierProvider.autoDispose` and `NotifierProvider.family` constructor tear-offs), future-proofing the codebase. |
| **Isolated Post Rebuilds** | Isolated `postLikeNotifierProvider(post)` | Tapping the like button only rebuilds the tapped `PostCard` rather than triggering a refresh of the entire paginated ListView. |
| **Spam-Click Debounce** | `1200 Milliseconds` | Gives ample time for spammed taps (e.g. 15 taps in 2 seconds) to settle, while keeping the persistence latency low enough to feel responsive. |
| **Network Coalescing** | Check if net state change is zero | If a user toggles like multiple times but ends up back on the *original* database state, the RPC network call is **skipped entirely**, eliminating database writes. |
| **Rollback Safety** | Sync state caching in Notifier | The stable database state is cached before the optimistic transition starts. Consecutive taps do not overwrite this rollback safety net, ensuring a flawless revert on API failure. |
| **Raw Image Fetching** | `HttpClient` from `dart:io` | Downloads the raw file bytes on tap over the network without preloading, tracking bytes chunk-by-chunk to render a real percentage progress bar without third-party dependencies. |

---

## 4. Supabase Setup Guidelines

To run this project, make sure your Supabase project contains the following tables and RPC:

### Schema Setup
```sql
-- Create posts table
CREATE TABLE posts (
    id SERIAL PRIMARY KEY,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    media_thumb_url TEXT NOT NULL,
    media_mobile_url TEXT NOT NULL,
    media_raw_url TEXT NOT NULL,
    like_count INT DEFAULT 0
);

-- Create user_likes mapping table
CREATE TABLE user_likes (
    user_id TEXT NOT NULL,
    post_id INT REFERENCES posts(id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, post_id)
);
```

### Database RPC Function (`toggle_like`)
```sql
CREATE OR REPLACE FUNCTION toggle_like(post_id INT, user_id TEXT)
RETURNS VOID AS $$
DECLARE
    liked_exists BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM user_likes 
        WHERE user_likes.post_id = toggle_like.post_id 
          AND user_likes.user_id = toggle_like.user_id
    ) INTO liked_exists;

    IF liked_exists THEN
        -- Unlike
        DELETE FROM user_likes 
        WHERE user_likes.post_id = toggle_like.post_id 
          AND user_likes.user_id = toggle_like.user_id;
        
        UPDATE posts 
        SET like_count = like_count - 1 
        WHERE id = toggle_like.post_id;
    ELSE
        -- Like
        INSERT INTO user_likes (post_id, user_id) 
        VALUES (toggle_like.post_id, toggle_like.user_id);
        
        UPDATE posts 
        SET like_count = like_count + 1 
        WHERE id = toggle_like.post_id;
    END IF;
END;
$$ LANGUAGE plpgsql;
```
