function articleView(ctx) {

  if(!(this instanceof articleView)) {
    return new articleView(ctx);
  }

  setPageName(ctx, true);

  this.ctx = ctx;
  this.id = null;
  this.vote = null;
  this.isFolderHierarchySupported = !!FEATURES.solution_folder_hierarchy;

  this.init();
}

articleView.prototype = {
  constructor: articleView,
  init: function() {
    this.id = this.ctx.params.article_id;
    $(PAGE_MAIN).html(PAGES_TEMPLATES.article_view({
      showLoader: true
    }));
    performServerCall({
      url: API_URLS.solution.show + this.id,
      type: 'GET',
      getPageData: true
    }).then(this.renderArticle.bind(this));
  },

  renderArticle: function(data) {
    if (data.error) {
      $(PAGE_MAIN).html(PAGES_TEMPLATES.article_view(data));
      this.renderRelatedArticles({});
      triggerFSEvent({
        event: FSEVENTS.PAGEUPDATE,
        detail: {
          ctx: this.ctx,
          page: PAGE_NAME[this.ctx.routePath],
          data: data
        }
      });
      return;
    }

    performServerCall({
      url: API_URLS.solution.related.replace('[article_id]', this.id),
      type: 'GET'
    }).then(this.renderRelatedArticles.bind(this));

    data.breadcrumbs = this.getBreadcrumbOption(data);
    data.attachments = data.attachments && data.attachments.concat(data.cloud_files);

    document.title = I18n.t("portal.page_title.article_view", {
      portal_name: PORTAL.name,
      article_title: data.title
    });

    $(PAGE_MAIN).html(PAGES_TEMPLATES.article_view(data));

    performServerCall({
      url: API_URLS.solution.feedback+this.id+"/hit",
      type: 'GET'
    });
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        page: PAGE_NAME[this.ctx.routePath],
        data: data
      }
    });
    this.handleFeedbackAndVotingDisplay(data);
    this.onAfterRendering();
  },

  getBreadcrumbOption: function(data) {

    var defaultBreadcrumb = {
      list: [
        {
          url: PAGE_URLS.home,
          content: I18n.t('portal.nav.home')
        }, {
          url: PAGE_URLS.solutions,
          content: I18n.t('portal.nav.solutions')
        }, {
          url: PAGE_URLS.solutions + '/' + data.category.id,
          content: data.category.name
        }, {
          url: PAGE_URLS.solutions_folder + data.folder.id,
          content: data.folder.name
        }
      ]
    }

    if(this.isFolderHierarchySupported) {
      return {
        longBreadcrumbOptions: {
          fn: SolutionUtils.renderBreadCrumb,
          args: {folderId: data.folder.id, category: data.category}
        },
        fallback_list: defaultBreadcrumb.list
      }
    }

    return defaultBreadcrumb;
  },

  handleFeedbackAndVotingDisplay: function(data) {
    var feedbackRegion = document.getElementById('articles-feedback-region');
    if (feedbackRegion) {
      if ((!PORTAL.logged_in && localStorage['vote_' + this.id]) ||
        (PORTAL.logged_in && data.voted_by_user)) {
        feedbackRegion.parentElement.removeChild(feedbackRegion);
      } else {
        this.attachEventsVoting();
      }
    }
  },

  onAfterRendering: function() {
    $LAB.script(window.LAB_URL_LIST.prism).wait(function () {
      var elements = document.querySelectorAll('[rel="highlighter"]');
      var element, attr, preHTML;
      for (var i = 0; i < elements.length; ++i) {
        element = elements[i];
        attr = element.getAttribute('data-code-brush');
        if (!element.getAttribute('highlighted')) {
          preHTML = element.innerHTML;
          element.classList.add('line-numbers');
          element.innerHTML = "<code class='language-" + attr + "'>" + preHTML + "</code>";
          element.setAttribute('highlighted', true);
        }
      }
      Prism.highlightAll();
    });

    $('.articles-detail-description').on('click', 'a[href^="#"]', function(event)  {
      event.preventDefault();

      var hash = this.getAttribute('href');
      SolutionUtils.scrollToFragment(hash);
      history.pushState(null, '', this.href);
    });
    window.scrollTo(0,0);

    if (document.location.hash) {
      SolutionUtils.scrollToFragment(document.location.hash);
    }
  },

  renderRelatedArticles: function(data) {
    $('#articles-related-container').html(PARTIALS.articles_related(data));
    triggerFSEvent({
      event: FSEVENTS.PAGEUPDATE,
      detail: {
        ctx: this.ctx,
        type: 'relatedArticlesUpdate',
        page: PAGE_NAME[this.ctx.routePath],
        data: data
      }
    });
  },

  renderVotingResult: function() {
    if (!PORTAL.logged_in) {
      localStorage['vote_' + this.id] = true;
    }
    var feedbackRegion = $('#articles-feedback-region');
    if (this.vote === 'yes') {
      feedbackRegion.html(PARTIALS.article_feedback_yes());
    }
    else {
      feedbackRegion.html(PARTIALS.article_feedback_no({
        id: this.id,
        logged_in: PORTAL.logged_in,
        feedbackOption: [{
          id: 'feedback-message-1',
          value: '1',
          key: 'portal.feedback.message.need_information'
        }, {
          id: 'feedback-message-2',
          value: '2',
          key: 'portal.feedback.message.difficult'
        }, {
          id: 'feedback-message-3',
          value: '3',
          key: 'portal.feedback.message.inaccurate'
        }, {
          id: 'feedback-message-4',
          value: '4',
          key: 'portal.feedback.message.missing'
        }]
      }));
      this.attachEventsFeedback();
    }
    document.getElementById('articles-feedback-msg').focus();
  },

  attachFeedbackEvents: function(btns, callback) {
    btns.forEach(function(btn) {
      var feedbackBtn = document.getElementById('feedback-' + btn + '-btn');
      feedbackBtn.addEventListener('click', callback, true);
    }.bind(this));
  },

  attachEventsVoting: function() {
    this.attachFeedbackEvents(['vote-yes', 'vote-no'], this.votingListener.bind(this));
  },

  attachEventsFeedback: function() {
    this.attachFeedbackEvents(['form-cancel', 'form-submit'], this.feedbackListener.bind(this));
  },

  votingListener: function(event) {
    event.preventDefault();
    this.vote = event.target.getAttribute('data-value');
    var url = API_URLS.solution.feedback + this.id + '/' + (
      this.vote === 'yes' ? 'thumbs_up' : 'feedback');
    var type = (this.vote === 'yes' ? 'PUT' : 'GET');
    performServerCall({
      url: url,
      type: type
    }).then(this.renderVotingResult.bind(this));
  },

  feedbackListener: function(event) {
    event.preventDefault();
    var type = event.target.getAttribute('data-type');
    if (type === 'cancel') {
      var feedbackRegion = $('#articles-feedback-region');
      feedbackRegion.html(PARTIALS.article_feedback());
      this.attachEventsVoting();
      return;
    }
    var feedbackForm = document.getElementById('articles-feedback-form');
    if (this.validate()) {
      this.submitForm(feedbackForm);
    }
    else if (!feedbackForm.getAttribute('data-event-attached')) {
      var formElements = feedbackForm.querySelectorAll('input, textarea');
      for (var i = 0; i < formElements.length; ++i) {
        formElements[i].addEventListener('change', validate, true);
      }
      feedbackForm.setAttribute('data-event-attached', true);
    }
  },

  submitForm: function(feedbackForm) {
    var feedbackFormCancelBtn = document.getElementById('feedback-form-cancel-btn');
    var feedbackFormSubmitBtn = document.getElementById('feedback-form-submit-btn');
    feedbackFormCancelBtn.disabled = true;
    feedbackFormSubmitBtn.disabled = true;
    performServerCall({
      url: feedbackForm.getAttribute('action') + '?' + $(feedbackForm).serialize(),
      type: 'POST',
    }).then(function () {
      document.getElementById('articles-feedback-region').classList.add('feedback-submitted');
      document.querySelector('.feedback-submit-msg').focus();
    }).catch(function () {
      feedbackFormCancelBtn.disabled = false;
      feedbackFormSubmitBtn.disabled = false;
      feedbackForm.reset();
    });
  },

  validate: function() {
    var feedbackForm = document.getElementById('articles-feedback-form');
    var emailEl = feedbackForm.elements["helpdesk_ticket[email]"];
    var isError = false;
    var errMsg = '';
    if (emailEl) {
      var email = emailEl.value;
      if (email.value == '') {
        isError = true;
        errMsg = I18n.t('portal.validation.required');
      }
      else if (!isValidEmail(email)) {
        isError = true;
        errMsg = I18n.t('portal.validation.email');
      }
      if (errMsg) {
        feedbackForm.classList.add('email-error');
        emailEl.setAttribute('aria-invalid', true);
      }
      else {
        feedbackForm.classList.remove('email-error');
        emailEl.setAttribute('aria-invalid', false);
      }
      document.getElementById('feedback-email-error').innerHTML = errMsg;
    }
    var selectOneEls = feedbackForm.querySelectorAll('[data-select-one="true"]');
    var isSelected = false;
    var i;
    for(i = 0; i < selectOneEls.length; ++i) {
      if (selectOneEls[i].type === 'checkbox') {
        isSelected = isSelected || selectOneEls[i].checked;
      }
      else if (selectOneEls[i].value.trim() !== '') {
        isSelected = true;
      }
    }
    if (!isSelected) {
      isError = true;
      feedbackForm.classList.add('select-one-error');
    }
    else {
      feedbackForm.classList.remove('select-one-error');
    }
    for (i = 0; i < selectOneEls.length; ++i) {
      selectOneEls[i].setAttribute('aria-invalid', !isSelected);
    }
    if (isError) {
      if (errMsg) {
        document.getElementById('helpdesk-ticket-email').focus();
      }
      else {
        document.querySelector('.articles-feedback-option input').focus();
      }
    }
    return !isError;
  }

} 