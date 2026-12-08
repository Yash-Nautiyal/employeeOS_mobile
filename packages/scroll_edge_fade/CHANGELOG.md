## 0.1.0

* Initial release.
* `ScrollEdgeFade`: fades a scroll view's start and end edges, only where
  more content is hidden, animated in and out. Vertical and horizontal,
  reversed lists included.
* `ScrollEdgeFadeBehavior`: applies the fade to every list in an app via
  `MaterialApp.scrollBehavior`, skipping page views, wheel pickers and text
  fields.
* Options: `extent`, `strength`, `duration`.
