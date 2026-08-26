/**
 * Brand Color Customization Script
 * 
 * @description
 *  This script is used to generate the brand colors for the agent portal based on the portal preferences from the backend cache.
 *  It uses the TailwindPaletteGenerator to generate the palette based on the hex color provided.
 *  It then generates the CSS variables for the light and dark themes and the system theme.
 *  It then updates the dynamic style element to contain the dynamically generated dew brand colors.
 *  It is loaded early in the head section and handles color customization for the agent portal.
 */

// Expose brand color utilities globally for reuse
window.BrandColorUtils = (function() {
    'use strict';

    var DEFAULT_DEW_COLOR = '#2362D9';

    // Generate CSS rules for both light and dark themes
    function generateThemeCss(themeClass, themeColors) {
        const cssVars = Object.entries(themeColors)
            .map(([key, value]) => `--brand-color-${key}: ${value};`)
            .join('\n');

        return `.${themeClass} {\n${cssVars}\n}`;
    }

    // Generate system theme CSS with media queries
    function generateSystemThemeCss(lightColors, darkColors) {
        const lightCssVars = Object.entries(lightColors)
            .map(([key, value]) => `--brand-color-${key}: ${value};`)
            .join('\n');

        const darkCssVars = Object.entries(darkColors)
            .map(([key, value]) => `--brand-color-${key}: ${value};`)
            .join('\n');

        return `.dew-system-theme {
    @media (prefers-color-scheme: light) {
        ${lightCssVars}
    }
    
    @media (prefers-color-scheme: dark) {
        ${darkCssVars}
    }
}`;
    }

    // Generate theme color mappings
    function generateThemes(hexWithHash, palette) {
        const normalizeHex = (hex) => (hex || '').toLowerCase();
        const isDefaultColor = normalizeHex(hexWithHash) === normalizeHex(DEFAULT_DEW_COLOR);
        if(isDefaultColor) {
            const defaultThemeColors = {
                primary: hexWithHash,
                surface: 'var(--color-fill-container)',
                active: 'var(--color-fill-semantic-info-mildest)',
                border: 'var(--color-fill-semantic-info-mild)',
                fill: 'var(--color-icon-selected)',
                text: 'var(--color-text-brand)',
            };
            return {
                dark: defaultThemeColors,
                light: defaultThemeColors,
            }; 
        }
        return {
            dark: {
                primary: hexWithHash,
                surface: palette['950'],
                active: palette['900'],
                border: palette['700'],
                fill: palette['300'],
                text: palette['300'],
            },
            light: {
                primary: hexWithHash,
                surface: palette['50'],
                active: palette['200'],
                border: palette['300'],
                fill: palette['600'],
                text: palette['700'],
            },
        };
    }

    // Apply brand colors to the page
    function applyBrandColors(hexWithHash) {
        try {
            const { generatePalette } = window.TailwindPaletteGenerator;
            const palette = generatePalette(hexWithHash);
            const themes = generateThemes(hexWithHash, palette);

            const lightThemeCss = generateThemeCss('dew-light-theme', themes.light);
            const darkThemeCss = generateThemeCss('dew-dark-theme', themes.dark);
            const systemThemeCss = generateSystemThemeCss(themes.light, themes.dark);

            // Create or update the dynamic style element
            let styleElement = document.getElementById('dew-brand-colors');
            if (!styleElement) {
                styleElement = document.createElement('style');
                styleElement.id = 'dew-brand-colors';
                styleElement.type = 'text/css';
                document.head.appendChild(styleElement);
            }

            // Set the CSS content with theme-scoped variables
            styleElement.textContent = `
/* Dynamic DEW Brand Colors - Generated from ${hexWithHash} */
${lightThemeCss}

${darkThemeCss}

${systemThemeCss}
            `.trim();

            return { palette, themes };
        } catch (error) {
            console.error('Error applying brand colors:', error);
            return null;
        }
    }

    // Public API
    return {
        DEFAULT_DEW_COLOR: DEFAULT_DEW_COLOR,
        generateThemes: generateThemes,
        generateThemeCss: generateThemeCss,
        generateSystemThemeCss: generateSystemThemeCss,
        applyBrandColors: applyBrandColors
    };
})();

// Initialize brand colors on page load using cache
(function () {
    'use strict';

    if (!window.portalPrefsCache) {
        console.error('Portal preferences cache not available');
        return;
    }

    if (!window.TailwindPaletteGenerator) {
        console.error('PaletteGenerator is not available to generate the required palette.');
        return;
    }

    try {
        const hexWithHash = window.portalPrefsCache.modernTabColor || window.BrandColorUtils.DEFAULT_DEW_COLOR;
        window.BrandColorUtils.applyBrandColors(hexWithHash);
    } catch (error) {
        console.error(error);
    }
})();