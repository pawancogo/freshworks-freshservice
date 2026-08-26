import { hbs } from "ember-cli-htmlbars";

export default {
  title: "ui-components/long-breadcrumbs/breadcrumb-item",
  component: "UiComponentLongBreadcrumbItem",
};

/**
 * Storybook story for the UiComponents::LongBreadcrumbs::BreadcrumbItem component.
 *
 * @component
 * @name Default
 * @description Renders a breadcrumb item with customizable breadcrumb data.
 *
 * @arg {Object} breadcrumb - Breadcrumb object containing title, testId, and optional navigation properties.
 * @arg {string} breadcrumb.title - The display title of the breadcrumb.
 * @arg {string} breadcrumb.testId - The test identifier for the breadcrumb.
 * @arg {Object} [breadcrumb.linkToPjax] - (Optional) Navigation object for PJAX transitions.
 * @arg {Object} breadcrumb.linkToPjax.transitionTo - Transition details for PJAX navigation.
 * @arg {string} breadcrumb.linkToPjax.transitionTo.name - The route name for PJAX transition.
 * @arg {Object} [breadcrumb.linkTo] - (Optional) Navigation object for standard Ember link-to.
 * @arg {string} breadcrumb.linkTo.route - The route name for Ember's link-to helper.
 * @arg {Array} breadcrumb.linkTo.models - The model(s) to pass to the route.
 *
 * @example <caption>With linkToPjax</caption>
 * {
 *   title: this.intl.t("fs.collaborate.title"),
 *   testId: 'collaborate-title',
 *   linkToPjax: {
 *     transitionTo: {
 *       name: "admin.collaborate",
 *     },
 *   },
 * }
 *
 * @example <caption>With link-to</caption>
 * {
 *   title: this.intl.t("fs.ams.admin.alert_integration.title"),
 *   testId: this.intl.t("fs.ams.admin.alert_integration.title"),
 *   linkTo: {
 *     route: "admin.itom.alert-integrations",
 *     models: []
 *   },
 * }
 */
export const Default = {
  render: (args) => {
    return {
      template: hbs`
            <UiComponents::LongBreadcrumbs::BreadcrumbItem
                @breadcrumb={{this.breadcrumb}}/>
            `,

      context: {
        ...args,
      },
    };
  },

  name: "Default",

  argTypes: {
        breadcrumb: {
            type: {
                name: "object",
            },
            description: 'Breadcrumb object containing title and testId.',
        }
  },

  args: {
    breadcrumb:  {
        title: 'Tickets',
        testId: 'tickets-list'
    }
  },
};

