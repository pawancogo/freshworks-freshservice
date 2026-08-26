import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { set } from '@ember/object';
import keyStrokes from 'freshservice/constants/keyboard-code-enums';
import { COMPONENTS_FOR_TABS, TAB_WITH_NOTIFICATION } from 'freshservice/constants/common/components-for-tab';
import { inject as service } from '@ember/service';
import { RESPONSIVE_TAB_NAV_CONFIG } from 'freshservice/constants/tickets/details';

export default class UiComponentsMultitabNavComponent extends Component {
    @service router;
    @service intl;

    isStaticPaneRender = this.args.isStaticPaneRender;
    maxNavCount = this.args.maxNavCount || 7;
    destination = this.args.destination;
    renderInPlace = this.args.renderInPlace;
    module = this.args.module;

    /**
     * bgLoadTabs :
     *  - To create tab content without visual activation
     *  - Suitable for cases, where some data manipulation is needed in the non-loaded tab
     *    (ex: BR on planning fields in Details tab in Change details page)
     */
    bgLoadTabs = this.args.bgLoadTabs;

    notificationTabs = TAB_WITH_NOTIFICATION[this.args.module];
    canvasContext = document.createElement('canvas').getContext('2d');
    responsiveTabNavConfig = this.args.responsiveTabNavConfig ? this.args.responsiveTabNavConfig : RESPONSIVE_TAB_NAV_CONFIG;

    tabs = this.args.tabs.map((tab, index) => {
        let paneCompoName = null;
        if(!this.isStaticPaneRender) {
            paneCompoName = (COMPONENTS_FOR_TABS[this.module][tab.name] || null);
        }
        return {
            ...tab,
            titleKey: `fs.${this.args.moduleName || 'tickets'}.tabs.${tab.name}`,
            paneContext: null,
            order: index+1,
            componentName: paneCompoName,
            render: true
        };
    })

    hasMoreTabs = this.tabs.length - this.maxNavCount >= 1;
    @tracked navTabs = null;
    @tracked moreTabs = null;
    @tracked currentTab = this.navTabs[0];
    @tracked hideMoreList = true;

    constructor() {
        super(...arguments);
        this.calculateTabs(this.tabs);
        if (this.args.retainCurrentTab) {
            let selectedTabName = this.router.currentRoute?.queryParams?.['current_tab'];
            let selectedTab = this.tabs.find((tab) => tab.name === selectedTabName);
            this.currentTab = selectedTab ? selectedTab : this.currentTab;
            this.updateNavAndMoreTab();
            if (!selectedTab) {
                this.updateTabQueryParam(this.currentTab);
            }
        } else if (this.args.currentTabPosition) {
            this.currentTab = this.navTabs[this.args.currentTabPosition];
        }
        this.resizeObserver = new ResizeObserver(this.onTabListResize);
    }

    get currentRouteTabName() {
        return this.args.retainCurrentTab && this.router.currentRoute?.queryParams?.['current_tab'];
    }

    @action
    setTabPaneWithCurrentRoute() {
        if(this.currentRouteTabName && this.currentTab.name !== this.currentRouteTabName) {
            const routeTabIsRendered = this.tabs.find(tab => ( tab.name === this.currentRouteTabName && tab.render ));
            if(routeTabIsRendered) {
                this.updateTabPane(this.currentRouteTabName);
            }
        }
    }

    get isActiveTabInMore() {
        if(this.hasMoreTabs && this.currentTab)
            return this.moreTabs.find(tab => tab.name == this.currentTab.name);
        return false;
    }

    tabHasCount(tab) {
        return Object.prototype.hasOwnProperty.call(tab, 'count');
    }

    get navbarDirectionClass() {
        return this.args.isVertical ? 'vertical-navbar' : 'horizontal-navbar';
    }

    calculateTabs(tabs) {
        this.navTabs = tabs.slice(0, this.maxNavCount);
        this.moreTabs = null;

        if(this.hasMoreTabs) {
            this.navTabs.pop();
            this.moreTabs = tabs.slice(this.maxNavCount - 1);
        }
    }

    updateNavAndMoreTab() {
        if(this.isActiveTabInMore) {
            if(this.args.responsiveTabNav) {
                this.reCalculateResponsiveTabNav();
            } else {
                this.navTabs.pop();
                this.navTabs = [...this.navTabs, this.currentTab];
                this.moreTabs = this.tabs.slice(this.maxNavCount-2).filter(tab => tab.name !== this.currentTab.name);
            }
        }
    }

    updateTabQueryParam(newTab, queryParam) {
        if (this.args.retainCurrentTab) {
            let currentRoute = this.router.currentRoute?.name;
            queryParam = queryParam ? queryParam : {};
            /*  if not queryParams, it coming from other routes to ticket details,
                so we need to do replaceState instead of pushState, otherwise there will be two details route in location history
                if queryParams exist, it can be use to find last active tab when browser back btn used
            */
            if (!this.router.currentRoute?.queryParams?.current_tab) {
                currentRoute && this.router.replaceWith(currentRoute, { queryParams: { current_tab: newTab.name, ...queryParam } });
            } else {
                currentRoute && this.router.transitionTo(currentRoute, { queryParams: { current_tab: newTab.name, highlight: null,  ...queryParam } });
            }
        }
    }

    triggerTabChange(tabName) {
        let tabToSelect = this.tabs.filter((tab) => {return tab.name === tabName})[0];
        this.currentTab && tabToSelect && this.setCurrentTab(this.currentTab, tabToSelect)
    }

    autoScrollTabContent() {
      // On tab activation, scroll to content top (without disturbing sticky state, if applicable)
      const isHeaderSticky = document.getElementById('wrap')?.classList.contains('is_header_stuck');
      isHeaderSticky && window.scrollTo({ top: 1, behavior: 'smooth' });
    }

    @action
    setRenderForHiddenTabs(tab) {
        let hiddenTabs = Object.keys(this.args.hideTabs);

        if (hiddenTabs.includes(tab.name)) {
            set(tab, 'render', !this.args.hideTabs[tab.name]);
        }
        return tab;
    }

    @action
    applyTabs() {
        let hiddenTabs = Object.keys(this.args.hideTabs);

        if (this.args.responsiveTabNav) {
            this.tabs.map(this.setRenderForHiddenTabs);

            this.reCalculateResponsiveTabNav();
        } else {
            this.navTabs = this.navTabs.map(this.setRenderForHiddenTabs);
        }
        // If the BR rule has executed when the tab is active. The reset to first Tab handler.
        if(hiddenTabs.includes(this.currentTab.name) && this.args.hideTabs[this.currentTab.name]) {
            this.triggerTabChange(this.args.tabs[0].name);
        }
    }

    @action
    setCurrentTab(oldTab, newTab,queryParam, ev) {
        this.autoScrollTabContent();
        ev?.preventDefault();
        oldTab.paneContext.toggleIsSelected();
        newTab.paneContext.toggleIsSelected();

        this.currentTab = this.tabs.find( ({ name }) => name === newTab.paneContext.contextFor );
        this.updateNavAndMoreTab();
        (!this.hideMoreList) && (this.toggleMoreDropdown());

        this.updateTabQueryParam(newTab, queryParam);

        this.args.onTabSelect?.(oldTab, newTab, ev);
    }

    @action
    updateTabPane(tabName, queryParam) { //Navigate to specific tab
        const tabToNav = this.tabs.find(tab => tab.name === tabName);
        tabToNav && this.setCurrentTab(this.currentTab, tabToNav, queryParam)
    }

    @action
    toggleMoreDropdown() {
        this.hideMoreList = !this.hideMoreList;
    }

    @action
    setPaneReference(paneRef) {
        let matchingPane = this.tabs.find( ({ name }) => name === paneRef.contextFor );

        if (matchingPane) {
            matchingPane.paneContext = paneRef;
        }

        if(this.checkActive(paneRef)) {
            paneRef.toggleIsSelected();
        } else {
            // If not active, check for bg load'ables ?
            const isBgLoadable = this.bgLoadTabs?.includes(matchingPane.name);

            if (isBgLoadable) {
								paneRef.isLoadedInBackground = true;
                matchingPane.paneContext.isContentLoaded = true;
                /* `matchingPane.paneContext.isSelected` is expected to be `false`,
                   so that that tab will not get activated in UI */
            }
        }
    }

    @action
    checkActive(tab) {
        return tab.contextFor === this.currentTab.name;
    }

    @action
    onFocusOutHandler(ev) {
        if(ev.relatedTarget) {
            const targetWithClass = ev.relatedTarget.classList;
            if(targetWithClass && targetWithClass.contains("multitab-moreitem")) {
                return;
            } else {
                this.hideMoreList = true;
            }
        }
        else {
            if(ev.target.id == "more-tabs-btn")
                this.hideMoreList = true;
        }
    }

    @action
    updateTabCount(countChange, tabToBeUpdated = null) {
        if (tabToBeUpdated?.target) tabToBeUpdated = null; //Handle Event

        let tabName = tabToBeUpdated ? tabToBeUpdated : this.currentTab.name;
        const tabToUpdate = this.tabs.find(tab => tab.name === tabName);

        if (this.tabHasCount(tabToUpdate)) {
            let count = Math.max(0, tabToUpdate.count + countChange);
            set(tabToUpdate, 'count', count);

            if (this.args.responsiveTabNav) this.reCalculateResponsiveTabNav();
            if (this.args.onTabCountUpdate) this.args.onTabCountUpdate(count, this.currentTab.name);
        }
        return;
    }

    @action
    updateTabTitle(titleTranslationKey) {
        const tabToUpdate = this.tabs.find(tab => tab.name === this.currentTab.name);
        set(tabToUpdate, 'titleKey', titleTranslationKey);
    }

    @action
    pendingNotification(tabName) {
        return this.notificationTabs?.includes(tabName) && this.args.notificationOptions?.[tabName]?.pendingNotification;
    }


    @action
    onTabListResize([elem]) {
        this.calculateResponsiveTabNav(elem.contentRect.width);
    }

    @action
    addResizeObserverOnTabNav(element) {
        if (this.args.responsiveTabNav) {
            this.resizeObserver.observe(element)
        }
    }

    @action
    removeResizeObserverOnTabNav(element) {
        if (this.args.responsiveTabNav) {
            this.resizeObserver.unobserve(element);
            this.resizeObserver.disconnect();
        }
    }

    @action
    calculateTabWidth(tab) {
        let { tab_text_font, tab_pill_font, tab_pill_width, tab_padding_width } = this.responsiveTabNavConfig;

        this.canvasContext.font = tab_text_font;
        const tabTextWidth = (tab?.titleKey && this.canvasContext.measureText(this.intl.t(tab?.titleKey)).width) || 0;
        let tabCountWidth = 0;

        //calculate tab pill width based on tab count
        if (tab?.count) {
            this.canvasContext.font = tab_pill_font;
            tabCountWidth = this.canvasContext.measureText(tab.count).width + tab_pill_width;
        }
        return tabTextWidth + tabCountWidth + tab_padding_width;
    }

    @action
    totalTabListWidth(tabs) {
        return tabs.reduce((acc, tab) => {
            acc += this.calculateTabWidth(tab);
            return acc;
        }, 0);
    }

    @action
    calculateResponsiveTabNav(containerWidth) {
        let { offset, more_tab_width } = this.responsiveTabNavConfig;
        let tempNavTabs = [], tempMoreTabs = [], poppedTab, poppedTabWidth;
        let renderedTabs = [...this.tabs].filter(tab => tab.render);
        let totalTabWidth = this.totalTabListWidth(renderedTabs) + offset;

        if (totalTabWidth < containerWidth) {
            this.hasMoreTabs = false;
            this.navTabs = renderedTabs;
            this.moreTabs = null;
        } else {
            tempNavTabs = renderedTabs;

            while (totalTabWidth + more_tab_width > containerWidth) {
                poppedTab = tempNavTabs.pop();
                if(this.checkActive(poppedTab.paneContext)) {//Check popped tab is current tab
                    poppedTab = tempNavTabs.pop();
                    tempNavTabs.push(this.currentTab);
                }
                tempMoreTabs.unshift(poppedTab)
                poppedTabWidth = this.calculateTabWidth(poppedTab);
                totalTabWidth -= poppedTabWidth;
            }

            this.hasMoreTabs = true;
            this.navTabs = tempNavTabs;
            this.moreTabs = tempMoreTabs;
        }
    }

    @action
    reCalculateResponsiveTabNav() {
        const containerWidth = document.querySelector('.multitab-navbar')?.clientWidth;
        this.calculateResponsiveTabNav(containerWidth);
    }

    @action
		onKeyDownHandler(ev) {
        const tabParent = findTabParent(ev);
        const tabs = this.hideMoreList ? Array.from(tabParent.querySelectorAll("button")) : Array.from(tabParent.querySelectorAll('button, li[role="tab"]'));
        let currentTabIndex = findTabIndex(tabs, ev.target);

        function activateTab() {
          ev.target.id != "more-tabs-btn" && ev.target.click();
        }

        function findTabIndex(tabs, target) {
            return tabs.findIndex( tab => tab == target )
        }

        function findTabParent(ev) {
            return ev.target.id == "more-tabs-btn" ? ev.target.parentElement.parentElement : ev.target.parentElement;
        }

        function gotoNext() {
            ((currentTabIndex == tabs.length - 1) && (currentTabIndex = -1));
            tabs[currentTabIndex + 1].focus();
        }

        function gotoPrev() {
            (currentTabIndex == 0 && (currentTabIndex = tabs.length));
            tabs[currentTabIndex - 1].focus();
        }

        function gotoLast() {
            tabs[tabs.length - 1].focus();
        }

        function gotoFirst() {
            tabs[0].focus();
        }

        const keySpecificHandler = {
            [keyStrokes.ENTER]: activateTab,
            [keyStrokes.SPACE]: activateTab,
            [keyStrokes.END]: gotoLast,
            [keyStrokes.HOME]: gotoFirst,
            [keyStrokes.LEFT_ARROW]: gotoPrev,
            [keyStrokes.UP_ARROW]: gotoPrev,
            [keyStrokes.RIGHT_ARROW]: gotoNext,
            [keyStrokes.DOWN_ARROW]: gotoNext,
            "default": () => {
                return;
            }
        }
			return (keySpecificHandler[ev.keyCode] || keySpecificHandler["default"])();
    }
}
