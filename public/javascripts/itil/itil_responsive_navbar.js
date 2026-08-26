!(function($){
    this.responsiveNav = function(){};
    responsiveNav.prototype = {
        resetContext: function (isExpanded) {
            if (isExpanded) {
                this.toggleMoreOption(false);
            } else {
                this.init(true);
                this.closeBottomApps();
            }

            this.handleAppsAndDropdown(isExpanded);
            jQuery(".nav-logo-wrapper,.side-nav-menu-wrap").removeClass("active-scroll");
            $(window).trigger('resize');
        },
        handleAppsAndDropdown: function(isExpanded) {
            if(isExpanded) {
                // bottom apps dropdown top to be adjust based on nav state
                $('.apps-button > ul').css('top', 'auto');
            } else {
                // bottom apps dropdown top to be adjust based on nav state
                $('.apps-button > ul').css('top', -(jQuery('.apps-button > ul').height() - 50));
            }
        },
        hideMoreButton: function(btn, ul) {
            $(btn).find('> a.ficon-more').removeClass('more-hover');
            $(btn).off('mouseenter','mouseleave');
            $(ul).find('li:not(".new_nav_li") > a, li.bottom-icon > a').off('click');
            $(ul).hide();
            $(btn).addClass('hide');
        },
        closeBottomApps: function() {
            // close apps dropdown if nav is not in expanded state
            $('.apps-button ul.dropdown-menu').hide();
            $('.apps-button').removeClass('open');
        },
        setSubNavEvents : function(){
            var moreBtn = $('#moreBtn');
            var moreUl = $(moreBtn).find('ul#moreMenu');
            var moreLis = $(moreUl).find('li');
            
            if(moreLis.length){
                $(moreBtn).find('a').on('keydown',(function(e){
                    if(e.keyCode==39){
                        $(moreUl).show();
                        $(moreBtn).find('> a').addClass('more-hover');
                         $(moreUl).offset({top: $(moreBtn).offset().top + parseInt(moreBtn[0].getStyles().marginTop) + moreBtn.height() - moreUl[0].offsetHeight});
                    }
                }
            ))
            }
        },
        attachKeyBoaredEvents: function(){            
            // A new menubar is created everytime dom is loaded or on resize
            if(this.menubar) {
                this.menubar.unbind();
                this.menubar = undefined;
            }
            this.menubar = new Menubar();
            this.menubar.init(document.getElementsByClassName('top_nav')[0]);
            var moreBtn = $('#moreBtn').find('a');
            if(moreBtn){
                $('#moreBtn').find('a').off('keydown');
            }            
            this.setSubNavEvents();
            
            if(!$('#product_updates').href)
                $('#product_updates').attr("href", "javascript:void(0)");
            if(this.quickHelpMenu)
                this.quickHelpMenu = undefined;
            this.quickHelpMenu = new MenubarForQuickHelp();

            // Since quick_help will not be present in all cases (ex: requester with view-project access viewing admin portal), adding this safe check
            var $qhContainer = document.getElementById("quick_help_container");
            this.quickHelpMenu.init($qhContainer && $qhContainer.lastElementChild);

            if(this.newListMenu)
                this.newListMenu = undefined;
            this.newListMenu = new AppMenu(document.getElementById("top_nav_new_list"), document.getElementById("top_nav_new"));
            new AppMenu(document.getElementById('my_work_dropdown'), document.getElementById('my_work_icon'), '[role="menuitem"]');

            if(document.querySelector('#bottom-icons nav') !== null) {
                var BottomAppsMenubar = new Menubar();
                BottomAppsMenubar.init(document.getElementById('bottom-icons'));
            }
        },
        init: function(fromResetContext){
            if($('.top_nav >nav> ul.header-tabs > li').length > 1) {
                var self = this;
                $('#fs-side-nav > li.new_nav_li:not(".bottom-icon, .new_more_li")').each(function(e,t) {
                    self.makeNewSpanForTab($(t),false);
                });

                function debouncer(){
                    self.toggleMoreOption(false);
                    self.applyMoreState();
                }

                var responsiveNavLayout = _.debounce(debouncer,100);

                window.onresize = function(){
                    // hide bottom menu if open when resizing
                    self.closeBottomApps();
                    responsiveNavLayout();
                };
                self.toggleMoreOption(true);
                self.applyMoreState(!fromResetContext);
                if(!fromResetContext) {
                    self.attachKeyBoaredEvents();
                }
            }
        },
        getExactTop: function(elem){
            return $(elem).offset().top - window.pageYOffset;
        },
        makeNewSpanForTab: function(thisTab, forMoreMenu){
            var newSpan = document.createElement('span');
            newSpan.classList.add('more-menu-title');
            if(thisTab.hasClass('bottom-icon')) {
                newSpan.innerText = thisTab.attr('data-tab-name').fs_capitalize();
            }
            else {
                newSpan.innerText = ((thisTab.find('> a')[0]).hasAttribute('title') ? thisTab.find('> a').attr('title') : thisTab.find('> a').attr('data-original-title'));
            }
            if(forMoreMenu) {
                $(thisTab).find('> a').removeClass('tooltip');
                $(thisTab.find('> a > span.ficon-more')).removeClass('ficon-more').addClass('ficon-arrow-right');
            }
            if(thisTab.hasClass('new_nav_li') && !forMoreMenu){
                var self = this;
                var subTabs = thisTab.find('> ul > li');
                subTabs.each(function(e,t){
                    $(t).find('> a span').remove();
                    var newSubSpan = self.makeNewSpanForTab($(t),forMoreMenu);
                    $(t).find('> a').append(newSubSpan);
                });
            }
            return newSpan;
        },
        removeSpanFromTab: function(thisTab){
            if(thisTab.first().hasClass('bottom-icon')) {
                thisTab.find('> a > span.more-menu-title').remove();
                thisTab.find('> a').addClass('tooltip');
            }
            else {
                if(!thisTab.hasClass('new_nav_li')){
                    $(thisTab).find('> a').addClass('tooltip');
                }
                $(thisTab).find('> a > span.more-menu-title').remove();
                $(thisTab).find('> a > span.ficon-arrow-right').addClass('ficon-more').removeClass('ficon-arrow-right');
            }
        },
        toggleMoreOption: function(recursiveCheck) {
            var navContainer=jQuery("#fs-side-nav")[0];
            var screenHeight = window.innerHeight;
            var navLis = $('.top_nav_bg #fs-side-nav').find(' > li');         // Nav Menu list shown directly in RL (Rail Nav)
            var moreLis = $('#moreMenu').find(' > li');                       // Nav Menu list inside More UL list
            var isNavExpanded = jQuery(".top_nav_bg").hasClass("expanded");
            var prevItem = $(navLis[navLis.length-2]);                        // Last actual Menu in the direct RL 
            var navItemHeight = prevItem[0].offsetHeight;
            var breakPoint = this.getExactTop(prevItem[0]) + navItemHeight*5;
            var continuePoint = breakPoint + navItemHeight;

            if (isNavExpanded) {
                var onboardingHeaderHeight = $('#personalisation-header').outerHeight() || 0;
                // TODO [CLEANUP_CLASSIC_UI]: The dewMigrationBannerHeight variable and its addition to the height calculation can be removed once DEW is rolled out to all users.
                var dewMigrationBannerHeight = $('#dew_migration_banner').outerHeight() || 0;
                screenHeight = window.outerHeight;
                navContainer.style.height = window.innerHeight - (200 + onboardingHeaderHeight + dewMigrationBannerHeight) + "px";    //bottom nav icon height reduced 
            } else {
                // navContainer.style.height = "0px"
            }

            // To Move Items from RL to More Menu
            if(screenHeight < breakPoint && navLis.length > 4 && !isNavExpanded) {
                $(prevItem.find('> a')).append(this.makeNewSpanForTab(prevItem, true));
                $('#moreMenu').prepend(prevItem);
                if((screenHeight > breakPoint) && recursiveCheck) {
                    return;
                }
                else {
                    this.toggleMoreOption(true);
                }
            }

            // To move items from the more menu to the RL
            if((continuePoint < screenHeight || isNavExpanded) && moreLis.length) {
                if(moreLis.first().hasClass('bottom-icon')) {
                    this.removeSpanFromTab(moreLis);    
                    // $(moreLis).insertAfter($('ul.header-tabs > #bottom-icons > script'));
                }
                else{
                    this.removeSpanFromTab(moreLis.first());
                    $(moreLis.first()).insertAfter($('#fs-side-nav > li:not("#moreBtn")').last());
                }
                if((continuePoint < screenHeight || isNavExpanded) && !recursiveCheck) {
                  this.toggleMoreOption(false);
                }
                else {
                    return;
                }
            }
        },
        applyMoreState: function(flag){
            var moreBtn = $('#moreBtn');
            var moreUl = $(moreBtn).find('ul#moreMenu');
            var timer;
            var moreLis = $(moreUl).find('li');
                $(moreUl).hide();
            if(moreLis.length) {
                if(moreLis.length == 1){
                    this.removeSpanFromTab(moreLis.first());
                    $(moreLis.first()).insertAfter($('#fs-side-nav > li:not("#moreBtn")').last());
                    this.hideMoreButton(moreBtn, moreUl);
                }else{
                    $(moreBtn).removeClass('hide');
                    $(moreBtn).mouseenter(function(){
                        if(timer) clearTimeout(timer);
                        
                        $(moreUl).show();
                        $(moreBtn).find('> a').addClass('more-hover');
                        $(moreUl).offset({top: $(moreBtn).offset().top + parseInt(moreBtn[0].getStyles().marginTop) + moreBtn.height() - moreUl[0].offsetHeight});
                    })
                    $(moreBtn).mouseleave(function(evt, eventData){
                        clearTimeout(timer);

                        var hideMoreBtn = function() {
                            $(moreBtn).find('> a').removeClass('more-hover');
                            $(moreUl).hide();
                        };

                        if (eventData && eventData.isClickEvent) {
                            // In case of click event we can immediately close the menu
                            hideMoreBtn();
                        } else {
                            timer = setTimeout(() => {
                                hideMoreBtn();
                           }, 300);
                        }
                    })
                    $(moreUl).find('li:not(".new_nav_li") > a, li.bottom-icon > a').click(function() {
                        $(moreBtn).trigger('mouseleave', { isClickEvent: true });
                    });
                    moreLis.hasClass('active') ? moreBtn.addClass('active') : moreBtn.removeClass('active');
                }
            }
            else {
                this.hideMoreButton(moreBtn, moreUl);
            }
            if(!flag) {
                this.attachKeyBoaredEvents();
            }
            
        }
    }

})(window.jQuery);

