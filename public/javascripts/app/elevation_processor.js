/**
 * ElevationProcessor class
 * Use this to for elevation related functionality.
 */

// If you are adding a 5th param to the constructor, dont. Instead make use of the options object.
function ElevationProcessor(isAddition, savedValue, draftValue, options) { 
  this.isAddition = isAddition;
  this.savedValue = savedValue;
  this.draftValue = draftValue;
 
  // Deconstructuring options object to get required properties
  this.agentName = options.agentName;
  this.IT_SUPERVISOR_ROLE_ID = options.IT_SUPERVISOR_ROLE_ID;
  this.WS_ADMIN_ROLE_ID = options.WS_ADMIN_ROLE_ID;
  this.BUSINESS_TEAM_SUPERVISOR_ROLE_ID = options.BUSINESS_TEAM_SUPERVISOR_ROLE_ID;
  this.agentType = options.agentType;
  this.isEsmCloudType = options.isEsmCloudType;
}

// Check if the user has the required roles to become a workspace manager
ElevationProcessor.prototype.hasRequiredRoles = function(rolesArray) {
  var config = {
    it_agent: {
      checkForRoles: function(roles) {
        return roles.includes(this.isEsmCloudType ? this.BUSINESS_TEAM_SUPERVISOR_ROLE_ID : this.IT_SUPERVISOR_ROLE_ID) && roles.includes(this.WS_ADMIN_ROLE_ID);
      }
    },
    business_agent: {
      checkForRoles: function(roles) {
        return (
          roles.includes(this.IT_SUPERVISOR_ROLE_ID) || roles.includes(this.BUSINESS_TEAM_SUPERVISOR_ROLE_ID))
        && roles.includes(this.WS_ADMIN_ROLE_ID);
      }
    }
  }
  return config[this.agentType].checkForRoles.call(this, rolesArray);
};

ElevationProcessor.prototype.isPromotion = function() {
  if (this.isAddition) {
    return this.hasRequiredRoles(this.draftValue);
  }
  return !this.hasRequiredRoles(this.savedValue) && this.hasRequiredRoles(this.draftValue);
};

ElevationProcessor.prototype.isDemotion = function() {
  if (this.isAddition) {
    return false;
  }
  return this.hasRequiredRoles(this.savedValue) && !this.hasRequiredRoles(this.draftValue);
};

// Open the elevation modal with the appropriate content type(alternating between promotion and demotion content)
ElevationProcessor.prototype.showElevationModal = function(contentType) {
  var agentName = this.agentName;
  var self = this;
  return new Promise(function(resolve, reject) {
    var $ = jQuery;
    var $modal = $('#elevate-modal');
    $modal.removeClass('hide'); // Unhide modal
  
    var MODAL_BODY_CONFIG = {
      demotion: {
        heading: I18n.t("js_translations.workspace.agents.demotion_confirmation.title", { name: agentName }),
        getContent: function() {
          if (self.agentType === 'business_agent' || self.isEsmCloudType) {
            return I18n.t('js_translations.workspace.agents.demotion_confirmation.description_business_agent', { name: agentName });
          }
          return I18n.t('js_translations.workspace.agents.demotion_confirmation.description', { name: agentName });
        }
      },
      elevation: {
        heading: I18n.t("js_translations.workspace.agents.elevation_confirmation.title", { name: agentName }),
        getContent: function() {
          return I18n.t("js_translations.workspace.agents.elevation_confirmation.description", { name: agentName });
        }
      }
    };

    // Set modal's content based on contentType
    $('#elevate-modal .elevation-modal-body .description').html(MODAL_BODY_CONFIG[contentType].getContent());
    $('#elevate-modal .elevation-modal-body .heading').html(MODAL_BODY_CONFIG[contentType].heading);
    

    $('#elevate-modal--footer').off('click').on('click', function(e) {
      var actionType = $(e.target).attr('action-type');

      switch (actionType) {
        case 'submit':
          $modal.addClass('hide');
          return resolve();
        case 'close':
          $modal.addClass('hide');
          return reject();
      }
    });
    return;
  });
};
