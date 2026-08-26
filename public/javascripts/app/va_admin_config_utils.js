jQuery(document).ready(function () {

  var vaAdminConfigUtils = {
    msteams: {
      unInstallUrl: "/integrations/marketplace_apps/msteams-freshservice/uninstall",
      confirmation: I18n.t('js_translations.virtual_agent.ms_teams.uninstall_confirmation'),
      uninstall_success: I18n.t('js_translations.uninstall_success')
    },
    slack: {
      unInstallUrl: "/integrations/marketplace_apps/service_bot_slack-freshservice/uninstall",
      confirmation: I18n.t('js_translations.virtual_agent.slack.uninstall_confirmation'),
      uninstall_success: I18n.t('js_translations.uninstall_success_slack')
    },
    sendFeedbackUrl: "/admin/virtual_agent/feedback",
    announcementCreatedUrl: "/admin/virtual_agent/announcement_status"
  };

  vaAdminConfigUtils.unInstallApp = function (type) {
    jQuery.ajax({
      url: vaAdminConfigUtils[type].unInstallUrl,
      type: "DELETE",
      success: function () {
        ItilUtil.showToastr(vaAdminConfigUtils[type].uninstall_success);
        window.location.reload();
      }
    })
  }

  vaAdminConfigUtils.announcementSaved = function () {
    jQuery(".va_create_announcement").addClass("created");
    jQuery.ajax({
      url: vaAdminConfigUtils.announcementCreatedUrl,
      type: "PUT"
      // success: function () {}
    });
    vaAdminConfigUtils.hidePopup();
  }

  vaAdminConfigUtils.hidePopup = function () {
    if (jQuery(".modal .close").length > 0) {
      jQuery(".modal .close").trigger('click')
    }
  }

  vaAdminConfigUtils.copyTextToClip = function () {
    var range = document.createRange();
    range.selectNode(document.getElementById('copy_announcement'));
    window.getSelection().removeAllRanges();
    window.getSelection().addRange(range);
    document.execCommand("copy");
    window.getSelection().removeAllRanges();
    ItilUtil.showToastr(I18n.t('js_translations.copy_clipboard'))
  }

  vaAdminConfigUtils.showFeedback = function () {
    jQuery(".projects-container .feedback-box").removeClass("hide");
    vaAdminConfigUtils.toggleFeedbackSend();
    jQuery("#project-feedback-msg").focus();
  };

  vaAdminConfigUtils.hideFeedback = function () {
    jQuery(".projects-container .feedback-box").addClass("hide");
  };

  vaAdminConfigUtils.toggleFeedbackSend = function () {
    jQuery("#project-feedback-btn").toggleClass("active", (jQuery("#project-feedback-msg").val().trim() !== ""));
  };

  vaAdminConfigUtils.handleUninstall = function (type) {
    // TODO [CLEANUP_CLASSIC_UI]: Remove width from the modal config below
    ItilUtil.createConfirmModal({
      width: "424px",
      title: I18n.t('js_translations.virtual_agent.helpcard.disconnect'),
      classes: "itil_new_dialog modal-small",
      submit_label: I18n.t('js_translations.virtual_agent.helpcard.disconnect'),
      content: vaAdminConfigUtils[type].confirmation,
      confirmCallback: function () {
        vaAdminConfigUtils.unInstallApp(type);
      }
    });
  }

  vaAdminConfigUtils.sendFeedback = function () {
    jQuery.ajax({
      type: "POST",
      url: vaAdminConfigUtils.sendFeedbackUrl,
      data: {
        "feedback": jQuery("#project-feedback-msg").val().trim()
      }
    })
      .done(function (response) {
        vaAdminConfigUtils.hideFeedback();
        jQuery(".projects-container #project-feedback-sent").removeClass("hide");
        jQuery("#project-feedback-msg").val("");
        setTimeout(function () {
          jQuery(".projects-container #project-feedback-sent").addClass("hide");
        }, 2000);
      })
  };

  //feedback widget handlings
  jQuery("#va-feedback-link").on("click", vaAdminConfigUtils.showFeedback);
  jQuery(".projects-container #project-feedback-box-close").on("click", vaAdminConfigUtils.hideFeedback);
  jQuery(".projects-container #project-feedback-btn").on("click", vaAdminConfigUtils.sendFeedback);
  jQuery(".projects-container #project-feedback-msg").on("input propertychange", vaAdminConfigUtils.toggleFeedbackSend);
  jQuery(".admin-title").html(I18n.t('js_translations.virtual_agent.card_2.heading'))

  //announcements  widget handlings
  jQuery(".virtual_agent_channels .ficon-delete.msteams-delete").on('click', function() {
    vaAdminConfigUtils.handleUninstall('msteams');
  });
  jQuery(".virtual_agent_channels .ficon-delete.slack-delete").on('click', function() {
    vaAdminConfigUtils.handleUninstall('slack');
  });
  jQuery("#new_edit_announcements_buttons_back").on("click", vaAdminConfigUtils.hidePopup);
  jQuery("#va-announcement-copy").on("click",vaAdminConfigUtils.copyTextToClip)
  jQuery(window).on('announcementSaved',vaAdminConfigUtils.announcementSaved);


  jQuery(".va_announcements #new_edit_announcements_buttons_save").on('click', function (e) {
    e.preventDefault();
    announcements.createUpdateAnnouncement(true);
  });
});