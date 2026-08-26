var announcements ={};
announcements.filters={};
announcements.filters.all = I18n.t('js_translations.agent_dashboard.announcement.filters.all');
announcements.filters.active = I18n.t('js_translations.agent_dashboard.announcement.filters.active');
announcements.filters.scheduled = I18n.t('js_translations.agent_dashboard.announcement.filters.scheduled');
announcements.filters.archived = I18n.t('js_translations.agent_dashboard.announcement.filters.archived');
announcements.loadingMessage = I18n.t('js_translations.agent_dashboard.announcement.loading_message');
announcements.updateFailedMessage = I18n.t('js_translations.agent_dashboard.announcement.failed_message');
announcements.deleteFailedMessage = I18n.t('js_translations.agent_dashboard.announcement.delete_failed_message');
announcements.saveButtonTxt = I18n.t('js_translations.save');
announcements.savingButtonTxt = I18n.t('js_translations.saving');
announcements.getAjax = function(url,type,data,successCb, errorCb){
    var ajaxOptions ={};
    if(typeof(data)=="function"){
        errorCb = successCb;
        successCb = data;
        data = {};
    }else{
        ajaxOptions.data = data;
    }
    ajaxOptions.url = url;
    ajaxOptions.type = type;
    ajaxOptions.contentType = "application/json",
    ajaxOptions.beforeSend = function(jqXHR, settings){
          if(window.APP_ENV == "development"){
            settings.crossDomain = true;
            settings.xhrFields = { withCredentials: true }
          }
        },
    ajaxOptions.success = successCb;
    if(errorCb!=undefined){
        ajaxOptions.error = errorCb;
    }
    jQuery.ajax(ajaxOptions);
}
announcements.showSection = function(selector){
    jQuery(".announcement_section").addClass("hide");
    jQuery(selector).removeClass("hide");
    if(selector=="#announcement-list" && announcements.reloadAnnouncements){
        announcements.reloadAnnouncements = false;
        announcements.loadAnnouncement();
    }
}
announcements.init = function(){
    var template = HBSUtils.getTemplate('agent_dashboard/announcements/announcements')({ create_announcement: announcementConstants.create_announcements || announcementConstants.manage_announcements });
    jQuery("#announcements_sidebar").html(template);
    announcements.loadAnnouncement();
    jQuery(document).on("shown.bs.modal","#announcement_sidebar_container", function(){
        jQuery(this).find(".modal-header button.close").removeAttr("data-dismiss").off("click").on("click", announcements.closeDialog);
    });
    jQuery(document).off(".announcementClose").on("keyup.announcementClose", function(e){
        if(e.which == 27){
            announcements.closeDialog();
        }
    });
}
announcements.closeDialog = function(){
    var isEditPage = jQuery("#new_edit_announcements").is(":visible");
    if(isEditPage && announcements.isFormChanged()){
        jQuery("#announcement_confirm_back").toggleClass("hide",false);
        jQuery("#ann_back_buttons_submit").off("click").on("click", function(){
            jQuery("#announcement_close").click();
            jQuery(document).off(".announcementClose");
        })
    }else{
        jQuery("#announcement_close").click();
        jQuery(document).off(".announcementClose");
    }
}
announcements.loadAnnouncement = function(e,state){
    jQuery("#announcement_sidebar_container").removeClass("hide");
    if(state==undefined){
        state="active";
    }
    announcements.fetchURL =  API_V2_PATH + "/announcements/filter/"+encodeURIComponent(state);
    var loadAnnouncementCB = function(data){
        var filters = data.filters;
        var filterEle = "";
        var stateClass = "";
        for(var i=0; i<filters.length;i++){
            stateClass = (state == filters[i])? "active" : "";
            var ele = "<li class='"+stateClass+"' data-filter='"+filters[i]+"'><a href='#' class='"+stateClass+"'>"+announcements.filters[filters[i]]+"</a></li>";
            filterEle += ele;
        }

        jQuery("#sorting_dropdown_list").html(filterEle);
        var template = HBSUtils.getTemplate('agent_dashboard/announcements/announcement_list')({
            announcements:data.announcements,
            msp:announcementConstants.msp_enabled,
            total_pages: data.total_pages,
            current_page: data.current_page,
            create_announcement: announcementConstants.create_announcements || announcementConstants.manage_announcements
        });
        jQuery("#announcements-topic").html(template);
        jQuery("#announcements_dropdown").text(announcements.filters[state]).attr("data-filter",state);
        announcements.showSection("#announcement-list");
        if(announcements.onLoadAnnouncement){
            announcements.showAnnouncement(null,announcements.onLoadAnnouncement);
            announcements.onLoadAnnouncement = false;
        }
    }
    var url = announcements.fetchURL + "?page=1";
    announcements.getAjax(url,"GET",loadAnnouncementCB);
}
announcements.loadForm = function(){
    var template = HBSUtils.getTemplate('agent_dashboard/announcements/new_edit_announcement')({
        msp:announcementConstants.msp_enabled, 
        department_search_enabled: announcementConstants.department_search_enabled,
        VISIBILITY_BY_SYMBOL: announcementConstants.announcementVisibilityConst,
        placeholder_format:announcementConstants.placeholder_format,
        API_V2_PATH:API_V2_PATH,
        privilegedWorkSpaces: announcementConstants.privilegedWorkSpaces,
        globalWorkspaceId: announcementConstants.globalWorkspaceId
    });
    jQuery("#new_edit_announcements_body").html(template);
}
announcements.hide = function(e){
    jQuery("#announcement_sidebar_container").addClass("hide");
}
announcements.newAnnouncement = function(){
    announcements.loadForm();
    announcements.showSection("#new_edit_announcements");
    jQuery("#new_edit_announcements_buttons_back").removeAttr("data-id");
    jQuery("#new_edit_announcements .announcement_list_back").removeAttr("data-id");
}
announcements.editAnnouncement = function(e){
    var fromShow = jQuery(e.target).hasClass("fromshow");
    var id = jQuery(this).attr("data-id");
    var editURL = API_V2_PATH + "/announcements/"+id+"/edit";
    var editAnnouncementCB = function(data){
        var template = HBSUtils.getTemplate('agent_dashboard/announcements/new_edit_announcement')({
            msp:announcementConstants.msp_enabled, 
            department_search_enabled: announcementConstants.department_search_enabled,
            VISIBILITY_BY_SYMBOL: announcementConstants.announcementVisibilityConst,
            announcement: data.announcement,
            accessible_values: data.accessible_values,
            edit:true,
            placeholder_format:announcementConstants.placeholder_format,
            API_V2_PATH:API_V2_PATH,
            is_active: data.announcement.is_active ? 'active' : ''
        });
        jQuery("#new_edit_announcements_body").html(template);
        if(fromShow){
            jQuery("#new_edit_announcements_buttons_back").attr("data-id",id);
            jQuery("#new_edit_announcements .announcement_list_back").attr("data-id",id);
        }else{
            jQuery("#new_edit_announcements_buttons_back").removeAttr("data-id");
            jQuery("#new_edit_announcements .announcement_list_back").removeAttr("data-id");
        }
        jQuery("#new_edit_announcements_buttons_save").attr("data-id",id);
        announcements.showSection("#new_edit_announcements");

        window.current_editing_announcement = data.announcement;
        current_editing_announcement['cc_list'] = current_editing_announcement.cc_list == "" ? [] : current_editing_announcement.cc_list.split(',');
        current_editing_announcement['group_values'] = data.accessible_values || [];
        announcements.markAsRead(id);
    }
    announcements.getAjax(editURL,"GET",editAnnouncementCB);
}
/*announcements.deleteAnnouncement = function(){
    var announcement_id = jQuery(this).attr("data-id");
    var fromShow = jQuery("#show_announcements").is(":visible");
    var parentObj = jQuery(this).closest(".ann_container");
    var cssEle = parentObj.position();
    cssEle.width = parentObj.outerWidth();
    cssEle.height = parentObj.innerHeight();
    jQuery("#announcements-delete-box").removeClass("hide");
    if(fromShow){
        jQuery("#announcements-delete-box-contents p").addClass("show_announcements_delete");
    }else{
        jQuery("#announcements-delete-box-contents p").removeClass("show_announcements_delete");
    }
    jQuery("#announcements-delete-box-contents").css(cssEle);
    jQuery("#delete_buttons_submit").attr("data-id",announcement_id);
}
announcements.showAnnouncement = function(e, announcement_id){
    jQuery("#announcement_confirm_back").toggleClass("hide",true);
    var id = announcement_id? announcement_id : jQuery(this).attr("data-id");
    if(e && jQuery(e.target).hasClass("show_announcement_back") && announcements.loadFromActivities){
        jQuery("#new_dashboard_announcements").click();
        announcements.loadFromActivities = false;
        jQuery("#agent_dashboard_sidebar_activities").click();
    }
    if(id==undefined){
        announcements.showSection("#announcement-list");
        return;
    }
    var showURL = API_V2_PATH + "/announcements/"+id;
    announcements.showSection("#show_announcements");
    var showAnnouncementCB = function(data){
        var template = HBSUtils.getTemplate('agent_dashboard/announcements/show_announcement')({announcement:data.announcement});
        jQuery("#show_announcements").html(template);
        announcements.showSection("#show_announcements");
    }
    var showAnnouncementErrorCB = function(a,b,c){
        var wrapper = jQuery("<div>",{ class :"show_announcement_error", html: I18n.t('js_translations.agent_dashboard.announcement.error_text')});
        jQuery("#show_announcements").html(wrapper);
    }
    jQuery("#show_announcements").empty();
    announcements.getAjax(showURL,"GET",showAnnouncementCB,showAnnouncementErrorCB);
}*/
announcements.compareData = function(){
    var show_confirm_prompt = false;
    var currentValues = {
        title: jQuery('#itil_announcement_title').val().trim() || '',
        body_html: jQuery('#add_announcement_text').getCode().trim(),
        visibility: jQuery('#s2id_visibilityStates').select2('val') || '' ,
        cc_list: jQuery('#s2id_cc_list').select2('val') || [],
        group_values: jQuery('#s2id_add_groups').length ? jQuery('#s2id_add_groups').select2('val') : [],
    }

    for(key in currentValues){
        if(_.isArray(currentValues[key]) && !_.isEmpty(_.difference(currentValues[key], current_editing_announcement[key]))){
            show_confirm_prompt = true;
        }else if(currentValues[key] != current_editing_announcement[key].toString().trim()){
            show_confirm_prompt = true;
        }
    }

    return show_confirm_prompt;
}
announcements.isFormChanged = function(){
    var updatedForm = jQuery("#itil_announcement_form").serialize();
    var formChanged = false;
    if(!announcements.saved && updatedForm!=announcements.defaultForm){
        formChanged = true;
    }
    return formChanged;
}
announcements.checkChangedForm = function(){
    var id = jQuery(this).attr("data-id");
    if(announcements.isFormChanged()){
        jQuery("#announcement_confirm_back").toggleClass("hide",false);
        if(id){
            jQuery("#ann_back_buttons_submit").attr("data-id",id);
        }else{
            jQuery("#ann_back_buttons_submit").removeAttr("data-id");
        }
        jQuery("#ann_back_buttons_submit").off("click").on("click", announcements.showAnnouncement);
    }else{
        announcements.saved = false;
        announcements.showAnnouncement(null,id);
    }
}
announcements.createUpdateAnnouncement = function(isVirtualAgent){
    var form = jQuery("#new_edit_announcements").find("form");
    if (!form.valid()) {	
        return false;  	
    }
    jQuery("#new_edit_announcements_buttons_save").attr("disabled","disabled").html(announcements.savingButtonTxt);
    if(jQuery('#itil_announcement_send_email').is(':checked') && jQuery('.edit_itil_announcement').length && announcements.compareData()){
        var parentObj = jQuery(this).closest('.announcement_section');
        var cssEle = parentObj.position();
        cssEle.width = parentObj.outerWidth();
        cssEle.height = parentObj.outerHeight();
        jQuery("#announcements-email-resend-confirm-box").css(cssEle).removeClass('hide');
    }else{
        announcements.ajaxSubmit(isVirtualAgent);
    }
}
/*announcements.getUnreadAnnouncements = function(activeIdx){
    var unreadAnnouncementsCB = function(response){
        data = response.data
        if(data.length){
            var template = HBSUtils.getTemplate('agent_dashboard/announcements/unread_announcement')({announcements: data });
            jQuery("#announcements_unread_notifications").html(template);
            announcement_slick.get(0).slick.slickGoTo(activeIdx);
        }else{
            jQuery("#announcements_unread_notifications").fadeOut();
        }
    }
    var unreadAnnouncementsErr = function(){
        jQuery("#announcements_unread_notifications").fadeOut();
    }
    announcements.getAjax(API_V2_PATH + "/announcements/fetch_unread_announcements","GET",unreadAnnouncementsCB, unreadAnnouncementsErr);
}
announcements.refreshUnreadWithCurrentState = function(){
    var activeIdx = jQuery("#announcement_carousel").find("div.slick-active").attr('data-slick-index');
    var lastItemNum = jQuery("#announcement_carousel .carousel-inner .item").length-1;
    if(activeIdx==lastItemNum){
        activeIdx=0;
    }
    announcements.getUnreadAnnouncements(activeIdx);
}
announcements.markAsRead = function(announcement_id){
    var markAsReadURL = API_V2_PATH + "/announcements/"+announcement_id+"/mark_as_read";
    var markAsReadCB = function(data){
        if(data.success == true){
            announcements.refreshUnreadWithCurrentState();
        }
    }
    announcements.getAjax(markAsReadURL,"POST",markAsReadCB);
}
announcements.onDeleteAnnouncements = function(){
    var announcement_id = jQuery(this).attr("data-id");
    if(!announcement_id){
        return false;
    }
    announcements.loadFromActivities = false;
    var deleteURL = API_V2_PATH + "/announcements/"+announcement_id;
    var onDeleteCB = function(data){
        ItilUtil.flashMsg(data.status,"#announcement-banner",3000);
            jQuery("#announcements-delete-box").addClass("hide");
            jQuery("#itil_announcement_"+announcement_id).remove();
            announcements.showSection("#announcement-list");
            if(!jQuery("#announcements-topic>li").length){
                var filter = jQuery("#announcements_dropdown").attr("data-filter");
                announcements.loadAnnouncement("",filter);
            }
    }
    var onDeleteFailure = function(){
        ItilUtil.flashMsg(announcements.deleteFailedMessage,"#announcement-banner",3000);
    }
    announcements.getAjax(deleteURL,"DELETE",onDeleteCB, onDeleteFailure);
}*/

announcements.attachEvents = function(){
    var annSidebarContainer = jQuery("#announcements_sidebar");
    annSidebarContainer.off(".announcementEvents");
    annSidebarContainer.on("click.announcementEvents","#sorting_dropdown_list li", function(e){
        announcements.loadAnnouncement(e, jQuery(this).attr("data-filter"));
    });
    annSidebarContainer.on("click.announcementEvents",".edit_announcement",announcements.editAnnouncement);
    annSidebarContainer.on("click.announcementEvents",".delete_announcement",announcements.deleteAnnouncement);
    annSidebarContainer.on("click.announcementEvents",".topic-title,#show_announcement_body .announcement_list_back, .show_announcement_error  .announcement_list_back",announcements.showAnnouncement);
    annSidebarContainer.on("click.announcementEvents","#new_edit_announcements_buttons_back,#new_edit_announcements .announcement_list_back",announcements.checkChangedForm);
    annSidebarContainer.on("click.announcementEvents","#ann_back_buttons_cancel",function(){
        jQuery("#announcement_confirm_back").toggleClass("hide",true);
    });
    annSidebarContainer.on("click.announcementEvents","#new_edit_announcements_buttons_save",announcements.createUpdateAnnouncement);
    annSidebarContainer.on("click.announcementEvents","#new_announcement,#new_announcement_link",announcements.newAnnouncement);
    annSidebarContainer.on("click.announcementEvents","#delete_buttons_cancel",function(){
        jQuery("#announcements-delete-box").addClass("hide");
    });
    annSidebarContainer.on("click.announcementEvents","#delete_buttons_submit",announcements.onDeleteAnnouncements);
    jQuery("#new_dashboard_announcements").click(announcements.init);
    jQuery("body").on("click",".redactor_btn_image,.redactor_dropdown a, .redactor_editor img",function(){
        var isSidebar = jQuery("#announcement_sidebar_container").is(":visible");
        jQuery('#redactor_modal').toggleClass("side-modal sidePanel_redactor_modal",isSidebar);
        jQuery("#redactor_modal_close").toggleClass("ficon-left_arrow_tail",isSidebar).html("&times;");
        jQuery("#redactor_modal_header").toggleClass("sideBarRedActHeader", isSidebar);
        if(isSidebar){
            jQuery("#redactor_modal_close").html("");
            jQuery("#redactor_modal_overlay").remove();
        }
    });

    annSidebarContainer.on('click.announcementEvents', '#announcements_resend_email', function(){
        var input_element = jQuery("<input>").attr({type: "hidden", class: "resend_email", name: "resend_email", value: "true"});
        jQuery("form.edit_itil_announcement").append(input_element);
        announcements.ajaxSubmit();
        jQuery('.resend_email').remove();
        jQuery("#announcements-email-resend-confirm-box").addClass("hide");
    });

    annSidebarContainer.on('click.announcementEvents', '#announcements_cancel_resend', function(){
        announcements.ajaxSubmit();
        jQuery("#announcements-email-resend-confirm-box").addClass("hide");
    });

    jQuery( "#announcements-topic" ).scroll(function() {
        jQuery("#announcements-topic").resize();
    });
}

announcements.ajaxSubmit = function(isVirtualAgent){
    var isEdit = jQuery("#itil_announcement_form").hasClass("edit_itil_announcement");
    var id = jQuery("#new_edit_announcements_buttons_save").attr("data-id");
    var fetchURL = API_V2_PATH + "/announcements";
    if(isEdit && id!=undefined){
        fetchURL = API_V2_PATH + "/announcements/"+id;
    }
    var methodType= isEdit?"PUT":"POST";

    var postData = jQuery("#itil_announcement_form").serializeObject();
    postData.itil_announcement.visibility = parseInt(postData.itil_announcement.visibility);
    if (postData.itil_announcement.workspace_id) {
        postData.itil_announcement.workspace_id = parseInt(postData.itil_announcement.workspace_id);
    }

    if(isVirtualAgent == true) {
        postData.virtual_agent = true;
    }

    var successCb = function(data){
        ItilUtil.flashMsg(data.status,"#announcement-banner",3000);
        if(data.id){
            announcements.reloadAnnouncements = true;
            announcements.saved = true;
            jQuery(window).trigger('announcementSaved');
            jQuery("#new_edit_announcements_buttons_back").attr("data-id",data.id);
            jQuery("#new_edit_announcements_buttons_back").click();
        }
        jQuery("#new_edit_announcements_buttons_save").removeAttr("disabled").html(announcements.saveButtonTxt);
    }
    var errorCb = function(data){
        ItilUtil.flashMsg(announcements.updateFailedMessage,"#announcement-banner",3000);
        jQuery("#new_edit_announcements_buttons_save").removeAttr("disabled").html(announcements.saveButtonTxt);
    }
    postData =  ItilUtil.protoJSONStringify(postData);
    announcements.getAjax(fetchURL,methodType,postData,successCb, errorCb)
}

jQuery(document).ready(function(){
    announcements.attachEvents();
    // announcements.getUnreadAnnouncements(0);
    // jQuery("#announcements_unread_notifications").on("click",".mark_as_read_link", function(){
    //     var announcement_id = jQuery(this).attr("data-id");
    //     announcements.markAsRead(announcement_id);
    // });
    // jQuery("#announcements_unread_notifications").on("click",".announcement-carousel_title", function(){
    //     announcements.onLoadAnnouncement = jQuery(this).attr("data-id");
    //     jQuery("#new_dashboard_announcements").click();
    // });
    // if(window.autoLoadAnnouncementId){
    //     announcements.onLoadAnnouncement = window.autoLoadAnnouncementId;
    //     jQuery("#new_dashboard_announcements").click();
    // }
});