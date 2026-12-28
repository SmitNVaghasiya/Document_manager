# Idea: thumbnails and dark mode (part of DM-6)

Not built today.

**Problem.** Rows look alike until opened; a white app is harsh at night.

## Thumbnails
Show a small picture of a JPG/PNG in place of the category icon in `widgets/document_tile.dart`, decoded at the icon's
size (`Image.file` with `cacheWidth`, `errorBuilder` back to the icon). PDFs keep the icon at first. Nothing is saved
to disk. The V3 design shows category icons, so this needs your yes; it also shows document contents in every list
(never for a locked person).

## Dark mode
The V3 design is light only. `utils/theme.dart` holds `const` colours that screens use directly, so dark mode means
turning `AppColors` into a theme extension and touching every screen, plus a dark palette to approve. Do it as its own
change with before and after pictures of every screen.

## Smallest first version
Thumbnails for images only: half a day. Dark mode: one to two days.

## Tests
A broken image shows the icon; a locked person shows no thumbnail; screenshots in both themes.

## Open questions
Thumbnails yes or no? Should dark follow the phone or be a switch?
