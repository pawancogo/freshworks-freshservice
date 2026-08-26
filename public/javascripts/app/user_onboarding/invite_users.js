var emailInputs = [];
var dynamicClass = (typeof Class === "undefined") ? ProtoClass : Class;

/**
 * Updates the submit button state based on email validation results.
 * Enables/disables the submit button based on email validation and input presence.
 * 
 * @param {string} inputString - Comma-separated string of email addresses to validate
 * @param {Object} options - Configuration object containing domain validation settings
 * @param {Object} [options.domains] - Domain validation configuration
 * @param {string[]} [options.domains.allowed_domains] - Array of allowed email domains
 * @param {string[]} [options.domains.restricted_domains] - Array of restricted email domains
 * @param {Object} [validation] - Optional pre-computed validation result from `validateAllEmails`. 
 * If provided, this function will use it instead of re-validating to improve performance.
 */
function updateSubmitButtonState(inputString, options, validation) {
  // This function controls the enabled/disabled state of the main submit button
  // based on the overall validity of the email inputs.
  var submitBtn = jQuery("#invite-users-modal-submit");
    
  // Use the provided validation result or re-validate if one isn't provided.
  var validationResult = validation || validateAllEmails(inputString, options); 

  // 1. Disable the button if the validation fails.
  if (!validationResult.valid) {
    submitBtn.prop("disabled", true).attr("disabled", "disabled");
  // 2. Enable the button if validation passes and the input is not empty.
  } else if (inputString && inputString.trim()) {
    submitBtn.prop("disabled", false).removeAttr("disabled");
  // 3. Disable the button if the input is empty.
  } else {
    submitBtn.prop("disabled", true).attr("disabled", "disabled");
  }
}

function buildRoleData(roleId, roleOptions) {
  var roleData = {
    role_id: roleId,
    assignment_scope: roleOptions.roleScope
  }
  if (roleOptions.isMspClientAclEnabled) {
    roleData.workspace_ids = [roleOptions.workspaceId];
  }
  return roleData;
}

var InviteUsers = dynamicClass.create({
  init: function (options) {
    var useDomainValidation = options.useDomainValidation;

    jQuery(document).on("click", ".trigger-invite-users", function (ev) {
      ev.preventDefault();
      if (options.canAddAgents) {
        jQuery("#open-invite-users-modal").trigger("click");
      } else {
        jQuery("#open-invite-users-limit-reached-modal").trigger("click");
      }
    });

    jQuery(document).on("show.bs.modal", "#invite-users-modal", function (ev) {
      var submitBtn = jQuery("#invite-users-modal-submit");

      if (useDomainValidation) {
        // For MSP, disable the button on modal open, until validation passes.
        if (submitBtn.length) {
          submitBtn.prop("disabled", true).attr("disabled", "disabled");
        }
      } else {
        // For non-MSP, ensure the button is enabled on modal open.
        if (submitBtn.is("[disabled]")) {
          submitBtn
            .text(I18n.t("js_translations.user_onboarding.send_invite"))
            .attr("disabled", false);
        }
      }
    });

    var teamEmailInput = jQuery("#team-email-input");
    if (teamEmailInput.length) {
      teamEmailInput.val('');
      teamEmailInput.select2({
        tags: [],
        tokenSeparators: [","],
        maximumSelectionSize: options.agentAdditionLimit,
        formatNoMatches: function () {
          return "  ";
        },
        formatSelection: function (result, container, query) {
          // This function is called for each email "tag" that is created in the Select2 input.
          // It performs instant validation on the entered email address.
          var email = result.text;

          // 1. Validate the email format using a regular expression.
          var isValidEntry = ItilUtil.REGEX_EMAIL.test(email);
        
          // 2. If the format is valid and domain validation is enabled (for MSP accounts),
          // proceed to validate the email's domain.
          if (isValidEntry && useDomainValidation) {
            var domainValidation = validateEmailDomain(email, options);
            isValidEntry = domainValidation.valid;
          }
        
          // 3. If the entry is invalid (either bad format or invalid domain),
          // add error classes to the UI to provide visual feedback.
          if (!isValidEntry) {
            // Adds a red border to the specific invalid email tag.
            container.closest(".select2-search-choice").addClass("error");
            // Adds the error state to the parent wrapper, which shows the error message div.
            jQuery(".input-wrapper").addClass("has-error");
          }
          return DOMPurify.sanitize(result.text);
        },
        formatSelectionTooBig: function (limit) {
          return "";
        },
        multiple: true,
        allowClear: true,
        selectOnBlur: true
      });
    }

    var select2Input = teamEmailInput
      .closest(".input-wrapper")
      .find(".select2-input");
    teamEmailInput.on("change", function (e) {
      // This event handler fires whenever the list of emails changes (add or remove).
      // It updates the email count, validates the entire list, and manages error messages.
      var inputString = teamEmailInput.val();
      var emailCount = (inputString && inputString.split(",").length) || 0;
      jQuery(".email-count").text(emailCount);
      var inputWrapper = jQuery(".input-wrapper");
      var errorText = inputWrapper.find(".error-text");

      if (useDomainValidation) {
        // For MSP accounts, perform detailed validation.
        var validation = validateAllEmails(inputString, options);

        if (!validation.valid) {
          // If validation fails, construct and display a specific error message.
          var errorMessage;
          if (validation.hasEmailFormatError) {
            // Prioritize the email format error message.
            errorMessage = I18n.t("js_translations.validation.email");
          } else if (validation.invalidDomains.length > 0) {
            // If format is ok, show the domain-related error.
            errorMessage = `${I18n.t("js_translations.user_onboarding.email_domains_error_msg")} ${validation.invalidDomains.join(', ')}`;
          }
          errorText.text(errorMessage);
        } else {
          // If validation passes, clear the error state.
          inputWrapper.removeClass("has-error");
        }
        // Finally, update the submit button's state based on the validation result.
        updateSubmitButtonState(inputString, options, validation);
      } else {
        // For non-MSP accounts, the validation is simpler.
        // It only checks for the presence of any invalid email tags.
        if (!jQuery(".input-wrapper .select2-choices .error").length) {
          // If no tags have the .error class, remove the error state.
          inputWrapper.removeClass("has-error");
        } else {
          // If there is at least one invalid tag, show a generic error message.
          errorText.text(I18n.t("js_translations.validation.email"));
        }
      }
    });

    select2Input.on("paste", function (e) {
      var pastedText = (e.originalEvent || e).clipboardData.getData(
        "text/plain"
      );
      var existingInput = teamEmailInput.val();
      var selectedOptions = (existingInput && existingInput.split(",")) || "";
      var remainingSelections =
        options.agentAdditionLimit - selectedOptions.length;
      // Calculate the number of selections that can be added from the pasted text
      var allowedSelections = Math.min(
        remainingSelections,
        pastedText.split(",").length
      );
      // If pasted text exceeds the remaining available selections, trim it
      if (allowedSelections < pastedText.split(",").length) {
        var trimmedText = pastedText
          .split(",")
          .slice(0, allowedSelections)
          .join(",");
        // Set the trimmed text as the new value of the input field
        select2Input.val(trimmedText + ",");
        // Prevent the default paste behavior
        e.preventDefault();
        teamEmailInput.trigger("blur");
      }
    });

    jQuery(document).on("click", "#invite-users-modal-submit", function (e) {
      var inputString = teamEmailInput.val();
      if (!inputString || jQuery(".input-wrapper").hasClass("has-error"))
        return;
      var inputArray = inputString.split(",");
      if (options.isInviteAgentV2) {
        emailInputs = inputArray;
        teamEmailInput.val("").trigger("change");
        jQuery("#invite-users-modal-cancel").trigger("click");
        jQuery("#open-invite-users-role-modal").trigger("click");
        inviteUsersWithRole = new InviteUsersWithRole();
        // Pass the onSubmitSuccess function to the role modal
        options.onSubmitSuccess = onSubmitSuccess;
        inviteUsersWithRole.init(options);
        return;
      }
      jQuery(this)
        .text(I18n.t("js_translations.user_onboarding.sending"))
        .attr("disabled", true);
      var payload = {
        workspace_id: options.workspaceId,
        invited_emails: inputArray,
        api_agent: {
          workspace_id: options.workspaceId,
          roles: [buildRoleData(options.roleId, options)],
        },
      };
      privateApiAjax({
        type: "POST",
        url: API_V2_PATH + "/agents/create-bulk-agents-in-workspace",
        datatype: "JSON",
        data: ItilUtil.jsonStringifyWrapper(payload),
        success: function (data, status, xhr) {
          successCallback(data, onSubmitSuccess);
        },
        error: function (xhr, status, error) {
          errorCallback(xhr);
        },
        complete: function() {
          teamEmailInput.val("").trigger("change");
          jQuery("#invite-users-modal").modal("hide");
        }
      });
    });

    jQuery(document).on(
      "click",
      "#invite-users-limit-reached-modal-submit",
      function (e) {
        jQuery("#invite-users-limit-reached-modal").modal("hide");
        openSubscriptionPage();
      }
    );

    jQuery(document).on(
      "click",
      "#invite-copilot-limit-reached-modal-submit",
      function (e) {
        jQuery("#invite-copilot-limit-reached-modal").modal("hide");
        openSubscriptionPage();
      }
    );  

    function openSubscriptionPage() {
      window.open(
        options.subscriptionurl,
        "_blank",
        "noopener,noreferrer"
      );
    }

    function onSubmitSuccess() {
      // in route /a/onboarding we are reloading after adding agent to show the completed icon and progress for personalisation onboarding task
      if (window.location.pathname == "/a/onboarding") {
        window.location.reload();
      }
    }
  }
});

var InviteUsersWithRole = dynamicClass.create({
  init: function (options) {
    var inviteUsersWithRoleModal = jQuery(".invite-users-role-modal");
    renderInitialFormRows();
    attachEventListeners();
    
    function renderInitialFormRows() {
      emailInputs.map((el, i) => generateRow(el, i));
    }

    function generateRow(email, i) {
      var lastElement = jQuery(".input-row-item:last-child .role-select");
      var lastElementId = lastElement.length ? jQuery(".input-row-item:last-child .role-select")[0].id.split('-')[2] : 0;
      var inputRow = HBSUtils.getPartials("get_started")["_invite_user_input_row"]();
      jQuery('.form-row-wrap').append(inputRow);
      var id = "role-select-" + (+lastElementId + 1);
      jQuery(".input-row:last .email-address-wrap input").val(email);
      jQuery(".input-row:last .role-select").attr("id", id);
      if (i >= 4) {
        jQuery(".add-agent").hide();
      }
      initMultiSelectDropdown(jQuery("#" + id));
    }

    function initMultiSelectDropdown(el) {
      var itAgentRole = options.rolesList.find(
        (el) => el.text === options.isEsmCloudType ? options.businessAgent : options.itAgentRole
      ) || {};
      var select2 = jQuery(el)
        .val([itAgentRole.id])
        .select2({
          data: options.rolesList,
          placeholder:  I18n.t("js_translations.user_onboarding.select_role"),
          dropdownCssClass: "invite-users-multiselect ",
          multiple: true,
          closeOnSelect: false,
          formatResult: function (option) {
            // Showing the options with a checkbox
            return (
              "<div class='multiselect-option'><label><span class='checkbox'></span>" +
              option.text +
              "</label></div>"
            );
          },
          formatSelection: function (option) {
            return option.text;
          }
        })
        .data("select2");
      initSelect2Multiselect(select2);
      jQuery(el).on("change", function (e) {
        var inputWrapper = jQuery(this).parent(".input-wrapper");
        if (!e.val.length) {
          jQuery(this).parent().find(".select2-custom-text").remove();
          inputWrapper.addClass("has-error");
          return;
        } else if (
          inputWrapper.hasClass("has-error")
        ) {
          inputWrapper.removeClass("has-error");
        }
        var data = jQuery(this).select2("data");
        var selected =
          "<span class='selected-role'>" + data[0].text + "</span>";
        if (e.val.length > 1) {
          selected +=
            "<span class='extra-roles'> +" + (e.val.length - 1) + "</span>";
        }
        // Show text 'n options selected' when more than one options are selected
        var selectedText =
          "<li class='select2-custom-text'>" + selected + "</li>";

        jQuery(this).parent().find(".select2-custom-text").remove();
        jQuery(this).parent().find(".select2-choices").prepend(selectedText);
      });
    }

    function attachEventListeners() {
      jQuery(inviteUsersWithRoleModal).on("click", ".delete-icon", deleteRow);
      jQuery(inviteUsersWithRoleModal).on("blur", ".email-input", validateEmailInput);
      jQuery(".add-agent").on("click", addAgentRow);
  
      jQuery("#invite-users-role-modal-submit").on("click", submitForm);
      jQuery(document).on("hide.bs.modal", "#invite-users-role-modal", onModalClose);
    }
    
    function detachEventListeners() {
      jQuery(inviteUsersWithRoleModal).off("click", ".delete-icon", deleteRow);
      jQuery(inviteUsersWithRoleModal).off("click", ".delete-icon", validateEmailInput);
      jQuery(".add-agent").off('click', addAgentRow);
      jQuery("#invite-users-role-modal-submit").off("click", submitForm);
      jQuery(document).off("hide.bs.modal", "#invite-users-role-modal", onModalClose)
    }

    function deleteRow() {
      const parentRow = jQuery(this).parent(".input-row");
      parentRow.remove();
      if (!jQuery(".add-agent").is(":visible")) {
        jQuery(".add-agent").show();
      }
    } 

    function validateEmailInput() {
      var inputWrapper = jQuery(this).parent(".input-wrapper");
      var errorText = inputWrapper.find(".error-text");
      var email = jQuery(this).val();

      // Clear previous errors before re-validating.
      inputWrapper.removeClass("has-error");
      errorText.text("");

      // If the input is empty, there's nothing to validate.
      if (!email) {
        return true;
      }

      // 1. First, validate the email format.
      if (!ItilUtil.REGEX_EMAIL.test(email)) {
        inputWrapper.addClass("has-error");
        errorText.text(I18n.t("js_translations.validation.email"));
        return false;
      }

      // 2. If format is correct, and domain validation is enabled (for MSP),
      // proceed to validate the email's domain.
      if (options.useDomainValidation) {
        var domainValidation = validateEmailDomain(email, options);
        if (!domainValidation.valid) {
          inputWrapper.addClass("has-error");
          // Construct the error message to show the specific invalid domain.
          var errorMessage = `${I18n.t("js_translations.user_onboarding.email_domains_error_msg")} ${domainValidation.invalidDomain}`;
          errorText.text(errorMessage);
          return false;
        }
      }

      // If all validation checks pass, the input is valid.
      return true;
    }

    function addAgentRow() {
      const length = jQuery(".input-row-item").length;
      generateRow("", length);
      jQuery(".input-row:last .email-address-wrap input").focus();
    }

    function submitForm() {
      if (jQuery(".input-wrapper").hasClass("has-error")) {
        return;
      }
      jQuery(this)
        .text(I18n.t("js_translations.user_onboarding.sending"))
        .attr("disabled", true);
      const agentRoles = [];
      jQuery(".input-row-item").each((i, row) => {
        var email = jQuery(row).find(".email-input").val();
        var roles = jQuery(row).find("input.role-select").val();
        var rolesArray = roles.split(",").map((role) => {
          return buildRoleData(Number(role), options);
        });
        agentRoles.push({
          email: email,
          roles: rolesArray
        });
      });
      var payload = {
        workspace_id: options.workspaceId,
        invited_agents: agentRoles
      };
      privateApiAjax({
        type: "POST",
        url: API_V2_PATH + "/agents/create-bulk-agents-in-workspace",
        datatype: "JSON",
        data: ItilUtil.jsonStringifyWrapper(payload),
        success: function (data, status, xhr) {
          successCallback(data, options.onSubmitSuccess || function(){});
        },
        error: function (xhr, status, error) {
          errorCallback(xhr);
        },
        complete: function() {
          var submitBtn = jQuery("#invite-users-role-modal-submit");
          jQuery("#invite-users-role-modal").modal("hide");
          if (submitBtn.is("[disabled]")) {
            submitBtn
              .text(I18n.t("js_translations.user_onboarding.send_invite"))
              .attr("disabled", false);
          }
        }
      });
    }

    function onModalClose() {
      clearFields();
      detachEventListeners();
    }

    function clearFields() {
      jQuery('.input-row-item').remove();
      jQuery(".add-agent").show();
    }
  },
});

function successCallback(data, onSubmitSuccess = () => {}) {
  var successMessage = "";
  var errorMessage = "";
  var warningMessage = "";
  var allSuccess = true;

  if (data.success_agents.length > 0) {
    successMessage = I18n.t(
      "js_translations.user_onboarding.invite_agents_toastr_msgs.successful_agents",
      { count: data.success_agents.length }
    );
  }

  if (data.failed_agents.length > 0) {
    errorMessage += I18n.t(
      "js_translations.user_onboarding.invite_agents_toastr_msgs.failured_agents",
      { emails: data.failed_agents.join(", ") }
    );
    allSuccess = false;
  }

  if (data.existing_agents.length > 0) {
    warningMessage += I18n.t(
      "js_translations.user_onboarding.invite_agents_toastr_msgs.existing_agents",
      { emails: data.existing_agents.join(", ") }
    );
    allSuccess = false;
  }

  if (data.failed_client_validation_agents.length > 0) {
    errorMessage += I18n.t(
      "js_translations.user_onboarding.invite_agents_toastr_msgs.failed_client_validation_agents",
      { emails: data.failed_client_validation_agents.join(", ") }
    );
    allSuccess = false;
  }

  if (allSuccess) {
    showToastr(
      I18n.t("js_translations.user_onboarding.invite_agents_toastr_msgs.success", { count: data.success_agents.length }),
      "success"
    );
    onSubmitSuccess();
  } else {
    if (errorMessage !== "") {
      showToastr(errorMessage, "error");
    }
    if (warningMessage !== "") {
      showToastr(warningMessage, "warning");
    }
    if (successMessage !== "") {
      showToastr(successMessage, "success");
    }
  }
}

function errorCallback(data) {
  var response = JSON.parse(data.responseText);
  var errorMsg =
    (response && response.message) || I18n.t("js_translations.user_onboarding.invite_agents_toastr_msgs.error");
  if (
    errorMsg ===
    I18n.t("js_translations.workspace.validation.agent_max_limit")
  ) {
    jQuery("#open-invite-users-limit-reached-modal").trigger("click");
  } else if (errorMsg ===
    I18n.t("js_translations.user_onboarding.copilot_limit_reached")) {
    jQuery("#open-invite-copilot-limit-reached-modal").trigger("click");
  } else {
    showToastr(errorMsg, "error");
  }
}

var showToastr = function (msg, type) {
  var toasterOptions = {
    target: "#body-container",
    timeOut: 5000,
  };
  if (jQuery("#ember-body-content:visible").length > 0) {
    toasterOptions.target = "#ember-body-content";
  }
  toastr[type](msg, "", toasterOptions);
};

/**
 * Validates a single email address against domain restrictions.
 * Checks if the email domain is allowed or restricted based on workspace configuration.
 * Supports both allowed domains (whitelist) and restricted domains (blacklist) modes.
 * 
 * @param {string} email - The email address to validate (e.g., "user@example.com")
 * @param {Object} options - Configuration object containing domain validation settings
 * @param {Object} [options.domains] - Domain validation configuration
 * @param {string[]} [options.domains.allowed_domains] - Array of allowed email domains (whitelist mode)
 * @param {string[]} [options.domains.restricted_domains] - Array of restricted email domains (blacklist mode)
 */
function validateEmailDomain(email, options) {
  const domain = email.split('@')[1];
  if (!domain) return { valid: false };

  const allowed = (options && options.domains && options.domains.allowed_domains) || [];
  const restricted = (options && options.domains && options.domains.restricted_domains) || [];
  if (
    (allowed.length > 0 && !allowed.includes(domain)) ||
    (restricted.length > 0 && restricted.includes(domain))
  ) {
    return { valid: false, invalidDomain: domain };
  }

  return { valid: true };
}

/**
 * Validates multiple email addresses from a comma-separated string.
 * Performs comprehensive validation including email format checking and domain validation.
 * Aggregates validation results to provide detailed error information for UI display.
 * Optimized for single error div approach - prioritizes email format errors over domain errors.
 * 
 * @param {string} inputString - Comma-separated string of email addresses to validate
 * @param {Object} options - Configuration object containing domain validation settings
 * @param {Object} [options.domains] - Domain validation configuration
 * @param {string[]} [options.domains.allowed_domains] - Array of allowed email domains
 * @param {string[]} [options.domains.restricted_domains] - Array of restricted email domains
 */
function validateAllEmails(inputString, options) {
  if (!inputString) return { valid: true, invalidDomains: [] };

  const emails = inputString.split(",").map(email => email.trim()).filter(Boolean);
  const invalidDomains = new Set();
  let hasEmailFormatError = false;

  for (const email of emails) {
    if (!ItilUtil.REGEX_EMAIL.test(email)) {
      hasEmailFormatError = true;
      continue;
    }
    const { valid, invalidDomain } = validateEmailDomain(email, options);
    if (!valid && invalidDomain) {
      invalidDomains.add(invalidDomain);
    }
  }
  
  return {
    valid: !hasEmailFormatError && invalidDomains.size === 0,
    hasEmailFormatError,
    invalidDomains: Array.from(invalidDomains)
  };
}
