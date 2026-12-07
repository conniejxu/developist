# Demo video renderer
Turns raw iPhone simulator screenshots into (1) an App Store app preview (886x1920, 30 fps, H.264 + silent stereo AAC) and (2) a 9:16 ad (1080x1920) with a phone frame, serif headlines, and an end card.

Needs: Node 18+, `npm i playwright && npx playwright install chromium`, and ffmpeg.

    node render.js specs/<app>.json store out/<app>-app-preview-886x1920.mp4
    node render.js specs/<app>.json ad    out/<app>-ad-9x16.mp4
    node render.js specs/<app>.json ad    /tmp/check.png --stills 1,5,9   # test frames

Spec: see specs/developist.json. Image/icon paths may be absolute or relative to the spec file.
- scene: img, dur (s), enter (push | fade | up | pop; default push), taps [{x,y,at}] (fractions of screen, seconds into scene), scroll [{from,to,y0,y1}] (fractions of image height), cap + sub (ad headline; `<em>` = italic serif; held until the next scene with a cap), pill (store caption; defaults to cap text).
- brand: bg, fg, muted, screenBg. name (may use `<em>`), icon, endLine, cta.
- Store version must stay 15-30 s total; ad adds a 2.6 s end card.
