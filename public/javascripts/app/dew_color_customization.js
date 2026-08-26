/**
 * DEW Color Customization Script
 * 
 * CONTEXT & LOADING:
 * - Loaded on: Portal Preference page (/account/portal-preference)
 * - Template: app/views/accounts/portal_preference.html.erb
 * - Execution: Client-side JavaScript for DEW (Freshworks Modern UI) color customization
 * 
 * PURPOSE:
 * - Handles UI theme switching between Classic UI and Freshworks DEW (Modern UI)
 * - Manages color selection and customization for DEW interface
 * - Provides predefined color palette and custom color picker functionality
 * - Handles mutual exclusivity between color selection and theme selection
 * - Applies real-time color changes
 * - Dynamically injects CSS variables for DEW colors from Ruby constants
 */
(function ($) {
  // DEW Color constants - dynamically generated from Ruby constants
  var DEW_COLORS = {};
  
  // Function to inject DEW color CSS variables dynamically
  function injectDewColorVariables() {
    if (window.customizationData && 
        window.customizationData.supportedDewColors) {
      
      // Create CSS rules for DEW color variables
      const cssVariables = window.customizationData.supportedDewColors
      .filter(color => color.key && color.hex)
      .map(color => `  --dew-color-${color.key}: ${color.hex};`)
      .join('\n');

      const cssRules = `:root {\n${cssVariables}\n}`;
      
      // Create or update the dynamic style element
      var styleElement = document.getElementById('dew-color-variables');
      if (!styleElement) {
        styleElement = document.createElement('style');
        styleElement.id = 'dew-color-variables';
        styleElement.type = 'text/css';

        // Set the CSS content with dynamic DEW color variables
        styleElement.textContent = '/* Dynamic DEW Color Variables - Generated from Ruby constants */\n' + cssRules;

        document.head.appendChild(styleElement);
      }
    }
  }
  
  // Build DEW_COLORS object from server-side data if available
  var SUPPORTED_DEW_COLORS_HEX = []; // Array to store hex values for quick lookup
  if (window.customizationData && 
      window.customizationData.supportedDewColors) {
      window.customizationData.supportedDewColors.forEach(function(color) {
        DEW_COLORS['var(--dew-color-' + color.key + ')'] = color.hex;
        // Store hex values (normalized - uppercase, no #) for quick lookup
        if (color.hex) {
          var normalizedHex = color.hex.replace('#', '').toUpperCase();
          SUPPORTED_DEW_COLORS_HEX.push(normalizedHex);
        }
      });
  }

  /**
   * Check if a color is from SUPPORTED_DEW_COLORS (predefined colors)
   * @param {string} color - Color in hex format (with or without #)
   * @returns {boolean} - True if color is from predefined colors
   */
  function isPredefinedColor(color) {
    if (!color) return false;
    var normalizedColor = color.replace('#', '').toUpperCase();
    return SUPPORTED_DEW_COLORS_HEX.indexOf(normalizedColor) !== -1;
  }

  // Expose isPredefinedColor to window for use in other scripts
  window.isPredefinedDewColor = isPredefinedColor;

  // Default color (first in the list)
  var DEFAULT_COLOR = window.BrandColorUtils ? window.BrandColorUtils.DEFAULT_DEW_COLOR : '#2362D9';


  $(document).ready(function() {
    // Inject DEW color CSS variables dynamically
    injectDewColorVariables();

    // Checkbox state is initialized in ERB template
    // Form automatically sends 'true' when checked, 'false' when unchecked (via hidden input)

    // TODO [CLEANUP_CLASSIC_UI]: Theme selection toggle can be removed when Classic UI is deprecated
    $('.ui-theme-radio').on('change', function() {
      var $radioButtons = $('.ui-theme-radio');
      var $selectedRadio = $(this);
      
      // Disable radio buttons and add visual feedback
      $radioButtons.attr('disabled', 'disabled');
      $('.ui-theme-selection-area').addClass('switching-ui');
      // Get current URL and modify dew_preview parameter
      var url = new URL(window.location);
      
      // Check if user selected Modern UI (dew preview)
      if ($selectedRadio.attr('id') === 'freshworks_dew' && (!window.portalPrefsCache.classicUIEnabled || window.portalPrefsCache.classicUIEnabled === 'true') ) {
        url.searchParams.set('preview', 'dew');
      } else if ($selectedRadio.attr('id') === 'classic_ui' && window.portalPrefsCache.classicUIEnabled === 'false') {
        url.searchParams.set('preview', 'classic');
      } else {
        url.searchParams.delete('preview');
      }
      
      // Redirect to the modified URL
      window.location.href = url.toString();
      
    });
  });

  // Initialize DEW color picker selection on page load
  var currentModernColor = $('#dewTabColor').val();
  var currentTheme = $('#themeId').val();
  
  // Use the current modern_tab_color as default, or fallback to predefined default
  var currentColor = currentModernColor && currentModernColor.trim() !== '' ? currentModernColor : DEFAULT_COLOR;
  
  // Only initialize color selection if no theme is selected (mutual exclusivity)
  if ((!currentTheme || currentTheme.trim() === '') && currentColor && currentColor.trim() !== '') {
    // Check if current color matches any predefined color
    var matchedOption = null;
    $('.dew-color-option').each(function() {
      var colorVar = $(this).data('color');
      if (DEW_COLORS[colorVar] === currentColor) {
        matchedOption = $(this);
        return false; // break
      }
    });
    
    if (matchedOption) {
      // Select the matching predefined option
      matchedOption.addClass('selected');
      
      // Apply override-accessible-color class based on toggle state
      if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.overrideAccessibleColorBasedOnToggle) {
        colorPickerUtils.overrideAccessibleColorBasedOnToggle();
      }
      
      // Reset custom color label to "Pick a custom color" when predefined color is selected
      if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.updateCustomColorLabel) {
        colorPickerUtils.updateCustomColorLabel('');
      }

    } else {
      // Custom color selected - update the picker background and show as selected
      $('.dewPickedColor').css('background-color', currentColor);
      $('.dewPickedColor').css('background-image', 'none');
      $('.dew-custom-color-picker').addClass('selected');
      // Apply override-accessible-color class based on toggle state
      if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.overrideAccessibleColorBasedOnToggle) {
        colorPickerUtils.overrideAccessibleColorBasedOnToggle();
      }
      
      // Update label - if color is predefined, show default text, otherwise show hex
      if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.updateCustomColorLabel) {
        // If current color is from predefined colors, show default "Pick a custom color" text
        if (isPredefinedColor(currentColor)) {
          colorPickerUtils.updateCustomColorLabel('');
        } else {
          colorPickerUtils.updateCustomColorLabel(currentColor);
        }
      }
    }
  }

  // Helper function to check and handle unsaved theme selection
  function handleUnsavedThemeSelection() {
    if (typeof colorPickerUtils === 'undefined' || typeof colorPickerUtils.performUnsavedNavigation !== 'function') {
      return true; // Proceed if colorPickerUtils not available
    }

    var currentThemeId = jQuery('input#themeId').val() || '';
    var initialThemeId = colorPickerUtils.initialThemeId || '';
    if (currentThemeId !== initialThemeId && currentThemeId.trim()) {
      return colorPickerUtils.performUnsavedNavigation(); // Returns false if user cancels
    }
    return true; // Proceed if no theme change or no theme selected
  }

  // Handle clicks on DEW color options (predefined colors)
  $('.dew-color-option').on('click', function(e) {
    e.preventDefault();
    e.stopPropagation();
    
    // Check if a theme was selected (unsaved) and call performUnsavedNavigation
    if (!handleUnsavedThemeSelection()) {
      return false; // User cancelled, don't proceed with color selection
    }

    var $option = $(this);
    var colorKey = $option.data('color');
    
    // Remove selected class from all options and custom picker
    $('.dew-color-option').removeClass('selected');
    $('.dew-color-option').removeClass('colorChanged');
    $('.dew-custom-color-picker').removeClass('selected');
    
    // Reset theme selections when color is selected (mutual exclusivity)
    $('.dew-theme-image').removeClass('selected');
    $('.dewPickedColor').css('background-color', '');
    $('.dewPickedColor').css('background-image', '');
    $('#themeId').val(''); // Clear theme_id for form submission
    ThemeUtil.resetTheme();
    
    // Reset custom color label to "Pick a custom color" when switching to predefined color
    if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.updateCustomColorLabel) {
      colorPickerUtils.updateCustomColorLabel('');
    }
    
    // Add selected class to clicked option
    $option.addClass('selected');
    $option.addClass('colorChanged');
    
    // Apply override-accessible-color class based on toggle state
    if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.overrideAccessibleColorBasedOnToggle) {
      colorPickerUtils.overrideAccessibleColorBasedOnToggle();
    }
    
    var actualColor = DEW_COLORS[colorKey] || colorKey;
    $('#dewTabColor').val(actualColor); // Set color value for form submission
    
    // Apply color styling (will use direct hex if apply_dew_color is false)
    colorPickerUtils.applyChoosenColors(actualColor.replace('#', ''));
    
    // Close the custom color picker when a color option is selected
    if (typeof colpickPicker !== 'undefined' && colpickPicker.length) {
      colpickPicker.hide();
      $('.dew-custom-color-picker').removeClass('pickerOpen');
    }
  });

  // Handle clicks on custom color picker
  $('.dew-custom-color-picker').on('click', function(e) {
    // Check if a theme was selected (unsaved) and call performUnsavedNavigation
    if (!handleUnsavedThemeSelection()) {
      return false; // User cancelled, don't proceed with color selection
    }

    // Remove selected state from all predefined options
    $('.dew-color-option').removeClass('selected');
    
    // Reset theme selections when custom color picker is selected (mutual exclusivity)
    $('.dew-theme-image').removeClass('selected');
    $('#themeId').val(''); // Clear theme_id for form submission
    ThemeUtil.resetTheme();
    
    // Add selected state to custom picker
    $(this).addClass('selected');
    
    // Apply override-accessible-color class based on toggle state
    if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.overrideAccessibleColorBasedOnToggle) {
      colorPickerUtils.overrideAccessibleColorBasedOnToggle();
    }
  });

  // Handle clicks on Classic UI color picker
  $('.classic-ui-controls .color-picker').on('click', function(e) {
    // Reset theme selections when color picker is selected (mutual exclusivity)
    $('.classic-theme-image').removeClass('selected');
    $('#themeId').val(''); // Clear theme_id for form submission
    ThemeUtil.resetTheme();
    
    // Add selected state to Classic UI color picker
    $(this).addClass('selected');
  });

// DEW Theme Selection Functionality
$('.dew-theme-card').on('click', function(e) {
  e.preventDefault();
  e.stopPropagation();
  
  var $themeCard = $(this);
  var $themeImage = $themeCard.find('.dew-theme-image');
  var themeId = $themeCard.data('theme-id');
  
  // Remove selected state from all theme images
  $('.dew-theme-image').removeClass('selected');
  
  // Reset color selections when theme is selected (mutual exclusivity)
  $('.dew-color-option').removeClass('selected');
  $('.dew-color-option').removeClass('colorChanged');
  $('.dew-custom-color-picker').removeClass('selected');
  $('#dewTabColor').val(DEFAULT_COLOR); // Set default color for form submission
  
  // Reset custom color picker visual state
  $('.dewPickedColor').css('background-color', '');
  $('.dewPickedColor').css('background-image', '');
  // Reset custom color label to default text
  if (typeof colorPickerUtils !== 'undefined' && colorPickerUtils.updateCustomColorLabel) {
    colorPickerUtils.updateCustomColorLabel('');
  }
  
  // Apply default color styling when theme is selected
  colorPickerUtils.applyChoosenColors(DEFAULT_COLOR.replace('#', ''));
  
  // Add selected state to clicked theme image
  $themeImage.addClass('selected');
  
  // Uncheck apply_dew_color checkbox when theme is selected (theme CSS should take precedence)
  var applyDewColorCheckbox = jQuery("#applyDewColor");
  if (applyDewColorCheckbox.length) {
    applyDewColorCheckbox.prop('checked', false);
    // Remove override-accessible-color class to allow theme styling
    jQuery("body").removeClass("override-accessible-color");
  }
  
  // Update the theme input for form submission
  $('#themeId').val(themeId);
  
  // Apply theme preview
  ThemeUtil.previewTheme(themeId);

  });

// Classic UI Theme Selection Functionality
$('.classic-theme-card').on('click', function(e) {
  e.preventDefault();
  e.stopPropagation();
  
  var $themeCard = $(this);
  var $themeImage = $themeCard.find('.classic-theme-image');
  var themeId = $themeCard.data('theme-id');
  
  // Remove selected state from all theme images
  $('.classic-theme-image').removeClass('selected');
  $('.dew-theme-image').removeClass('selected');
  
  // Reset color selections when theme is selected (mutual exclusivity)
  $('.dew-color-option').removeClass('selected');
  $('.dew-custom-color-picker').removeClass('selected');
  $('#dewTabColor').val(DEFAULT_COLOR); // Reset to user's current default color for form submission
  
  // Add selected state to clicked theme image
  $themeImage.addClass('selected');
  
  // Update the theme input for form submission
  $('#themeId').val(themeId);
  
  // Apply theme preview
  ThemeUtil.previewTheme(themeId);
  
});

// Initialize DEW theme selection on page load
if (currentTheme && currentTheme.trim() !== '') {
  $('.dew-theme-card[data-theme-id="' + currentTheme + '"] .dew-theme-image').addClass('selected');
  $('.classic-theme-card[data-theme-id="' + currentTheme + '"] .classic-theme-image').addClass('selected');
  ThemeUtil.appliedTheme = 'theme-' + currentTheme;
  colorPickerUtils.disable();
}

})(jQuery);
