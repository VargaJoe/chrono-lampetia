# Solar Time Skin System Documentation

For runtime community packages, use the versioned [external package contract](community_skin_packages.md), its complete example and Python helper. This guide also describes historical bundled JSON; its extra fields are not automatically supported by the strict external importer. Android/Windows imports resolve app, preview, Today and widget assets from the same private package store.

## Overview
The Solar Time app uses a flexible skin system that separates visual styling (colors, typography, effects) from structural layout (clock face style). This allows for maximum customization while maintaining consistency.

## Components

### Clock Face Styles
Clock face styles define the structural layout of the analog clock, independent of visual styling:

1. **Full Face**
   - All hour numbers (1-12)
   - Minute ticks
   - Hour ticks
   - Optional brand text

2. **Standard**
   - Hour numbers (1-12)
   - Hour ticks

3. **Minimal**
   - Cardinal numbers only (12, 3, 6, 9)
   - Hour ticks

4. **Basic**
   - Hour ticks only
   - No numbers

5. **Simple**
   - Just clock hands
   - No ticks or numbers

### Skin Configuration
Each skin is defined by a JSON configuration file that specifies:
- Visual styling (colors, typography)
- Image assets (backgrounds, clock faces)
- Default clock face style
- Metadata (name, author, version)

## Creating Custom Skins

### 1. Create a JSON Configuration File
Create a new file in `assets/skins/` with a `.json` extension:

```json
{
  "id": "your_skin_id",
  "name": "Your Skin Name",
  "description": "A brief description of your skin",
  "author": "Your Name",
  "version": "1.0.0",
  "enabled": true,
  "defaultFaceStyle": "standard",
  "backgroundImage": "assets/images/your_background.jpg",
  "clockFaceImage": "assets/images/your_clock_face.jpg",
  "enabled": true,
  "defaultFaceStyle": "standard",
  "lightColors": {
    "primary": "#FF0000",
    "secondary": "#00FF00",
    "background": "#FFFFFF",
    "surface": "#F5F5F5",
    "onPrimary": "#FFFFFF",
    "onSecondary": "#000000",
    "onBackground": "#000000",
    "onSurface": "#000000",
    "accent": "#0000FF",
    "error": "#FF0000"
  },
  "darkColors": {
    "primary": "#FF5555",
    "secondary": "#55FF55",
    "background": "#121212",
    "surface": "#1E1E1E",
    "onPrimary": "#000000",
    "onSecondary": "#FFFFFF",
    "onBackground": "#FFFFFF",
    "onSurface": "#FFFFFF",
    "accent": "#5555FF",
    "error": "#FF5555"
  },
  "typography": {
    "fontFamily": "Roboto",
    "displayFontFamily": null,
    "headingWeight": 700,
    "bodyWeight": 400
  }
}
```

### 2. Color Guidelines
- Use contrasting colors for better readability
- Consider both light and dark themes
- Test combinations for accessibility
- Provide appropriate contrast ratios

### 3. Image Assets
Skins can include custom images for enhanced visual appeal:

#### Background Images
- **Purpose**: Full-screen background texture behind all UI elements
- **Format**: JPG or PNG recommended for better compression
- **Path**: Relative to `assets/` directory (e.g., `"assets/images/your_background.jpg"`)
- **Optional**: If not specified, color-based backgrounds are used

#### Clock Face Images
- **Purpose**: Background texture for the analog clock face
- **Format**: JPG or PNG with transparent or solid backgrounds
- **Path**: Relative to `assets/` directory (e.g., `"assets/images/your_clock_face.jpg"`)
- **Behavior**: Images are clipped to circular shape and serve as background texture
- **Layering**: Procedural clock elements (ticks, numbers, hands) are drawn on top
- **Optional**: If not specified, gradient or solid color backgrounds are used

#### Image Guidelines
- Use high-quality images optimized for the target resolution
- Consider aspect ratios - clock face images work best as squares
- Test image loading performance on target devices
- Ensure images complement rather than compete with clock readability

### 4. Typography Guidelines
- Choose readable fonts for clock numbers
- Consider font weight for visibility
- Test font rendering at different sizes

### 5. Testing Your Skin
1. Place your JSON file in `assets/skins/`
2. Add any required images to `assets/images/`
3. Restart the app to load the new skin
4. Test in both light and dark modes
5. Test with different clock face styles
6. Verify image loading and positioning
7. Verify glow effects if used
8. Test on different screen sizes

### 5. Best Practices
- Use semantic color names in your design process
- Test with different screen sizes
- Consider color-blind users
- Provide adequate contrast
- Keep the design consistent
- Document any special features

## File Structure
```
assets/
  skins/
    your_skin.json      # Your custom skin
    minimal.json        # Built-in minimal skin
    nature.json        # Example nature theme
    ...
```

## Technical Details

### Color Format
Colors can be specified in hex format:
- `"#RRGGBB"` for colors without alpha
- `"#AARRGGBB"` for colors with alpha

### Available Face Styles
- `"full"`
- `"standard"`
- `"minimal"`
- `"basic"`
- `"simple"`

### Font Weights
- 100: Thin
- 300: Light
- 400: Regular
- 500: Medium
- 700: Bold
- 900: Black

## Troubleshooting

### Common Issues
1. **Skin not loading**
   - Check JSON syntax
   - Verify file location
   - Confirm all required fields

2. **Colors not appearing correctly**
   - Verify hex color format
   - Check contrast ratios
   - Test in both themes

3. **Images not loading**
   - Verify image file exists in `assets/images/`
   - Check image path in JSON (should be relative to `assets/`)
   - Ensure image format is supported (JPG, PNG)
   - Check pubspec.yaml includes the images directory
   - Verify image dimensions are appropriate

4. **Clock face image issues**
   - Ensure image loads as background texture (procedural elements should be visible on top)
   - Test with different clock face styles
   - Verify circular clipping works correctly

5. **Font not working**
   - Ensure font is included in pubspec.yaml
   - Check font family name
   - Verify font weight availability


---

## Freeze / backlog (2026-09-02)

Lásd: [visual_skins_freeze_and_backlog.md](visual_skins_freeze_and_backlog.md) — jelenlegi skinek, pótlandó skinek, settings ismert hibák. Feature freeze; settings fix később.

