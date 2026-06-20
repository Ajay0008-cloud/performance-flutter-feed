# Supabase Infinite Performance Feed

A high-performance Flutter application implementing an optimized infinite scrolling post feed integrated with a Supabase backend and Riverpod state management.

---

## 🎬 Screen Recording Demo

https://github.com/user-attachments/assets/c39cb8a9-162f-42b2-94be-efe83c314f4e

*(If the video does not render above, you can view the video file directly: [app_demo.mp4](app_demo.mp4))*

---

## 🚀 Key Features

### 1. Infinite Feed Pagination
* Fetches post records in batches of 10 using standard Postgrest REST queries.
* Features a custom scroll physics listener to fetch subsequent pages as the user nears the list bounds.
* Support for Native Pull-to-Refresh resetting the cursor back to page 0.

### 2. Optimistic Likes & Debouncing
* **1200ms Interactive Debounce:** Rapid user interactions are buffered to prevent redundant database hits.
* **Coalescing Engine:** If a user toggle results back to the initial state within the window, the network RPC invocation is completely bypassed.
* **Tactile Bounce Anim:** The like icon features a micro-animation scale-bounce on activation.
* **Sync Fallback:** Automatically rolls back UI states and presents user-friendly error bars if server calls fail.

### 3. GPU Rasterization Optimization
* **`RepaintBoundary` Isolation:** Card view structures are isolated onto their own rendering texture layers. Heavy operations like complex blur shadow computations and anti-aliased edge clipping are cached, keeping scroll operations consistently running at 60/120 FPS.

### 4. RAM Budget Management
* **Bounded Image Decoding:** Restricts the thumbnail decode dimensions inside memory using `cacheWidth: 600`.
* **Tiered Loading:** Instantly loads the cached card thumbnail upon navigating to details before lazily fading in the higher-resolution version.
* **Lazy Raw Streaming:** Raw images are never preloaded. Real-time file download progress is rendered dynamically via raw HTTP body streams.

### 5. Mock Mode Fallback
* Safely runs without any server configuration. The app detects unconfigured credentials and auto-switches to an in-memory database mock, letting you run and demo the app instantly out-of-the-box.

---

## ⚙️ Project Setup

1. Copy the environment template:
   ```bash
   cp .env.example .env
   ```
2. Set your Supabase keys inside the `.env` file (if left empty or unconfigured, the app will run in **Mock Mode** using high-quality local sample data):
   ```ini
   SUPABASE_URL=https://your-project-ref.supabase.co
   SUPABASE_ANON_KEY=your-anon-key
   ```
3. Fetch dependencies and run:
   ```bash
   flutter pub get
   flutter run
   ```

---

## 🛠️ Verification & Auditing
A comprehensive step-by-step verification guide detailing how to confirm GPU rasterization bounds, image sizing limits, and RAM usage on DevTools can be found in [dev_tools_verification_guide.md](dev_tools_verification_guide.md).
