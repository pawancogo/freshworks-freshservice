export default {
			"msp_enabled": false,
			"id": "draft",
			"portal_id": 1,
			"updated_at": "2023-05-30T18:12:35+05:30",
			"description": "Default Version",
			"title": "Default",
			"content": {
			  "pages": {
				"user_login": "<section class=\"login-page\">\n\n  <div class=\"login-section agent-login\">\n    {{#if fresh_id}}\n      <section class=\"login-header\" aria-label=\"{{translate \"portal.aria.agent_login\"}}\">\n        <h2>{{translate \"portal.agent_login_info\"}}</h2>\n        <a href=\"{{fresh_url}}\" aria-label=\"{{translate \"portal.agent_login_info\"}}, {{translate \"portal.agent_signin\"}}\">{{translate \"portal.agent_signin\"}}</a>\n      </section>\n    {{/if}}\n    <div class=\"illustration-container\"></div>\n  </div>\n\n  <div class=\"login-section requestor-login\">\n    <section id=\"login-form\" aria-label=\"{{translate \"portal.aria.requester_login\"}}\">\n      {{> login_form }}\n      {{#if google_sso}}\n        <div class=\"google-sign-in\">\n          <a href=\"/google/login\">\n            {{image class=\"google-signin\" src=\"/portal_v2/google-signin.png\" alt=(translate \"portal.aria.google_sso\")}}\n          </a>\n        </div>\n      {{/if}}\n    </section>\n    <section id=\"forgot-form\" aria-label=\"{{translate \"portal.aria.requester_forgot\"}}\">\n      <h2 tabindex=\"-1\" class=\"forgot-header\">{{translate \"portal.forgot_password.title\"}}</h2>\n      <div class=\"forgot-description\">{{translate \"portal.forgot_password.description\"}}</div>\n      {{> forgot_password_form}}\n    </section>\n  </div>\n\n</section>",
				"portal_home": "<div>Search Layout<div/>",
				"ticket_list": "<section class=\"page-wrapper\" id=\"sec-ticket-list\">\n  <section class=\"page-header\">\n    {{> ticket_filter}}\n  </section>\n  <section class=\"page-body loading\">\n    {{> loader}}\n    {{#paginate \n      list                = 'ticket.list' \n      id                  = \"ul-ticket-list\" \n      class               = \"list-container\" \n      perPage             = 10 \n      params              = ticket_params\n      paginationContainer = \"nav-ticket-list\"\n      }}\n      <a href=\"/support/tickets/{{display_id}}\">\n        <h3>{{subject}} <span class=\"display-id\">#{{human_display_id}}</span></h3>\n        <p>\n          <span class=\"created-on\">{{translate \"portal.created_on\" created_on=(dateFormat datetime=created_at formatType=\"dateTimeWithoutSecsAt\" showTime=true)}}</span>\n          <span class=\"source source-{{source.id}}\">{{translate \"portal.tickets.source_via\" source=(unescapeHTMLEntities source.name)}}</span>\n          {{#if responder_id}}\n            <span class=\"assign-to\">{{translate \"portal.tickets.assign_to\"}} {{unescapeHTMLEntities responder_name}}</span>\n          {{/if}}\n        </p>\n        <span class=\"status status-{{status.id}} {{#if active}}active{{/if}}\">{{unescapeHTMLEntities status.name}}</span>\n      </a>\n    {{/paginate}}\n    <nav id=\"nav-ticket-list\"></nav>\n    <div class=\"no-result-container\">\n      {{translate \"portal.tickets.no_tickets\"}}\n    </div>\n  </section>\n</section>",
				"ticket_view": "<div>Search Layout<div/>",
				"user_signup": "<section class=\"signup-container\">\n  <div class=\"page-loader\">\n    {{> loader}}\n  </div>\n  <section class=\"signup-form-fields hide\">\n    <form id=\"signup-form\" action=\"{{ page_urls.signup }}\" method='post'>\n      {{{authtoken}}}\n      <fieldset>\n        <legend>\n          <h2 class=\"signup-title\" tabindex=\"-1\">\n            {{ translate 'portal.signup_form.signup_title' portal_name=portal.name}}\n          </h2>\n        </legend>\n        <section id=\"signup-fields\">\n        \n        </section>\n        <section class=\"signup-footer\">\n          <div class=\"captcha-container\">\n            {{#if siteKey}}\n              {{>recaptcha}}\n            {{/if}}\n          </div>\n          <button type=\"submit\" class=\"btn btn-primary\" id=\"signup-submit\">\n            {{ translate 'portal.signup_form.register'}}\n          </button>\n          <a href=\"{{ page_urls.home }}\" role='button' class=\"btn btn-secondary\" id=\"signup-cancel-btn\">\n            {{ translate 'portal.cancel'}}\n          </a>\n        </section>\n      </fieldset>\n    </form>\n  </section>\n</section>",
				"article_list": "<div>Search Layout<div/>",
				"article_view": "<div class=\"articles-container\">\n  <section class=\"articles-detail-container\">\n    {{#if showLoader}}\n      <div class=\"articles-detail-loader-container\">\n        {{> loader}}\n        {{> loader}}\n      </div>\n    {{else if error}}\n      <div>{{error}}</div>\n    {{else}}\n      {{> breadcrumbs breadcrumbs}}\n      <article class=\"articles-detail-content\">\n        <header class=\"articles-detail-header\">\n          <div class=\"articles-detail-header-item\">\n            <h1 class=\"articles-detail-title\">{{title}}</h1>\n            <span class=\"articles-detail-time\">{{translate \"portal.modified_on\" modified_on=(dateFormat datetime=modified_at formatType=\"dateTimeWithoutSecsAt\" showTime=true)}}</span>\n          </div>\n        </header>\n        <div class=\"articles-detail-description\">{{safe_string description}}</div>\n        {{#if attachments.length}}\n          {{fsAttachments attachments}}\n        {{/if}}\n      </article>\n      <div id=\"articles-options\">\n        <div id=\"articles-feedback-region\" class=\"articles-feedback-region\" role=\"region\" aria-label=\"{{translate 'portal.aria.feedback'}}\">\n          {{> article_feedback}}\n        </div>\n        <button class=\"btn btn-secondary articles-detail-print-btn\" onclick=\"print();\">\n          {{image src=\"/images/portal_v2/printer.svg\" role=\"presentation\" class=\"solutions-print-icon\" }}\n          <span>{{translate \"portal.article.print_article\"}}</span>\n        </button>\n      </div>\n    {{/if}}\n  </section>\n  <aside id=\"articles-related-container\" class=\"articles-related-container\" role=\"region\" aria-labelledby=\"articles-related-header\">\n    {{> loader}}\n  </aside>\n</div>",
				"search_layout": "<div>Search Layout<div/>",
				"search_result":  "<div>Search Result<div/>",
				"solution_home":  "<div>Search Result<div/>",
				"submit_ticket":  "<div>Search Result<div/>",
				"announcement_view": "{{#if showLoader}}\n  <div class=\"announcement-detail-loader\">\n    {{> loader}}\n    {{> loader}}\n  </div>\n{{else}}\n  <div class=\"announcement-detail-nav\">\n    <a href=\"/support/announcements\" class=\"back\">\n      <span class=\"ficon-arrow-left back-icon\" role=\"presentation\"></span>{{translate \"portal.announcements_sidebar.back_to_announcements\"}}\n    </a>\n  </div>\n  <article class=\"announcement-detail-container\">\n    <header class=\"announcement-detail-header\">\n      <div class=\"announcement-postedby-img\">\n        {{avatar name=user.name url=user.avatar_url class=\"user-profile-pic\"}}\n      </div>\n      <div class=\"announcement-content\">\n        <h1 tabindex=\"-1\" id=\"announcement-detail-title\" class=\"announcement-title announcement-detail-title\">{{title}}</h1>\n        <p class=\"announcement-postedby\">{{{ translate \"portal.announcements_sidebar.posted_by\" user_name=user.name created_on=(timediff planned_start_date) }}}</p>\n      </div>\n    </header>\n    <div class=\"announcement-detail-description\">{{safe_string description}}</div>\n  </article>\n{{/if}}",
				"pending_approvals": "<section class=\"page-wrapper\" id=\"sec-approval-list\">\n  <section class=\"approvalpage-header\"> \n   {{> breadcrumbs url=breadcrumbs}}\n   {{> approval_filter }}\n  </section>\n   <section class=\"page-body loading\">\n    {{> loader}}\n    {{#paginate \n      list                = 'approval.list' \n      id                  = \"ul-ticket-list\" \n      class               = \"approval_list-container\" \n      perPage             = 10\n      params              = approval_params\n      paginationContainer = \"nav-approval-list\"\n      }}\n      <a href=\"{{approval_url}}\" target=\"_blank\" rel=\"noreferrer noopener\">\n        <h3>{{approvable.subject}}{{#not (eq approvable.type 'approval_module_mapping') }}<span class=\"display-id\"> #{{approvable.human_display_id}}</span>{{/not}}</h3>\n        <p>\n        {{#unless (eq approval_status \"requested\") }}\n          <span class=\"created-on\"> \n            {{translate (concat \"portal.pending_approvals_list.\" approval_status \"_on\") responded_at=(dateFormat   datetime=responded_at formatType=\"dateTimeWithoutSecsAt\" showTime=true)}}\n          </span>\n        {{else}}\n          <span class=\"created-on\">\n            {{translate \"portal.pending_approvals_list.sent_on\" updated_at=(dateFormat datetime=approval_sent_on formatType=\"dateTimeWithoutSecsAt\" showTime=true)}}\n          </span>\n         {{#if approvable.source_name}}\n          <span class=\"source source-{{source.id}}\">- {{translate \"portal.tickets.sources_via\" source=approvable.source_name}}</span>\n          {{else}}\n         <span class=\"source source-{{source.id}}\">- {{translate \"portal.pending_via_approvals\"}}</span>\n         {{/if}}\n        {{/unless}}\n        </p>\n      </a>\n    {{/paginate}}\n    <nav id=\"nav-approval-list\"></nav>\n    <div class=\"no-approvalresult-container\">\n      {{translate \"portal.no_pending_approvals\"}}\n    </div>\n  </section>\n</section>",
				"solution_category": "<h3 id=\"solutions-category-title\" class=\"solutions-category-title\" tabindex=\"-1\">{{category_name}}</h3>\n{{#if folders.length}}\n  <div id=\"solutions-folder-list\" class=\"solutions-content-list\" role=\"region\" aria-label=\"{{translate 'portal.aria.solutions.folders_list'}}\">\n    {{> solutions_folder_list_item }}\n  </div>\n{{else}}\n  <div class=\"solutions-empty-content-icon solutions-no-articles-category-icon\"></div>\n  <p class=\"solutions-empty-content-text\">\n    <span id=\"solutions-empty-content-text\" tabindex=\"-1\">{{translate \"portal.solutions.empty_category\"}}</span>\n  </p>\n{{/if}}",
				"announcements_home": "<h1 tabindex=\"-1\" id=\"modal-header\" class=\"announcement-header\">{{translate \"portal.announcements_sidebar.title\"}}</h1>\n{{#if announcements.length}}\n\t<ul tabindex=\"-1\" class=\"announcements-list\">\n    {{#each announcements}}\n      <li class=\"announcement-list-item\">\n        <a class=\"announcement-link\" href=\"/support/announcements/{{id}}\">\n          <div class=\"announcement-postedby-img\">\n            {{avatar name=user.name url=user.avatar_url class=\"user-profile-pic\"}}\n          </div>\n          <div class=\"announcement-content\">\n            <h2 class=\"announcement-title\">{{title}}</h2>\n            <p class=\"announcement-postedby\">{{{ translate \"portal.announcements_sidebar.posted_by\" user_name=user.name created_on=(timediff planned_start_date) }}}</p>\n          </div>\n        </a>\n      </li>\n    {{/each}}\n\t</ul>\n{{else}}\n\t<div class=\"announcement-no-item\">\n\t\t<div class=\"no-item-content no-item-img\"></div>\n\t\t<span id=\"no-announcement-msg\" tabindex=\"-1\" class=\"no-item-content\">{{translate \"portal.announcements_sidebar.no_announcements\"}}</span>\n\t</div>\n{{/if}}"
			  },
			  "template": {
				"preferences": {
				  "bg_color": "#ebeff3",
				  "header_color": "#ffffff",
				  "footer_color": "#ffffff",
				  "baseFont": "Roboto",
				  "textColor": "#12344d",
				  "headingsFont": "Roboto",
				  "headingsColor": "#12344d",
				  "secondaryFont": "Roboto",
				  "secondaryColor": "#475867",
				  "linkColor": "#2C5CC5",
				  "linkColorHover": "#283da5",
				  "nav_background": "#ffffff",
				  "nav_active": "#2C5CC5",
				  "nav_hover": "#ebeff3",
				  "nonResponsive": "false",
				  "fontWeightSemibold": "600",
				  "fontWeightBold": "700",
				  "headingsWeightSemibold": "600",
				  "headingsWeightBold": "700",
				  "secondaryWeightSemibold": "600",
				  "secondaryWeightBold": "700"
				},
				"custom_css": "",
				"header": "<div>Search Layout<div/>",
				"footer": "<div class=\"clearfix\">\n  {{#unless portal.copyrights}}\n    {{> portal_copyrights}}\n  {{/unless}}\n</div>",
				"layout": "<section id=\"toast-container\"\n    class=\"toast-top-right\"\n    aria-live=\"assertive\"\n    aria-atomic=\"true\">\n</section>\n\n<header id=\"header-main\"></header>\n<main id=\"page-main\"></main>\n<footer id=\"footer-main\"></footer>\n\n<section id=\"search-layout-container\" class=\"hide\"></section>\n<section id=\"wormhole\" aria-hidden=\"true\"></section>",
				"head": "<!-- Default meta -->\n<meta charset=\"utf-8\" />\n<meta http-equiv=\"X-UA-Compatible\" content=\"IE=edge,chrome=1\" />\n<meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">\n\n<!-- Stop search engine crawling -->\n<META NAME=\"ROBOTS\" CONTENT=\"NOINDEX\">\n<META NAME=\"ROBOTS\" CONTENT=\"NOFOLLOW\">"
			  }
			},
			"published_by": {},
			"draft": true,
			"portal": {
			  "id": 1,
			  "host": "localhost.freshservice-dev.com",
			  "name": "Test Account",
			  "try_it_out": false,
			  "main_portal": true
			},
			"modified_pages": [],
			"support_v1": false,
			"try_portal_designer_erm": false
		  
	};