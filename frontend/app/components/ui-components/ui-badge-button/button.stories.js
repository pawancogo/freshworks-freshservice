import { hbs } from 'ember-cli-htmlbars';

// This is an example of a story where multiple states of the component are rendered side by side
export default {
  title: 'ui-components/button',
  component: 'UiComponentsButton',
};

export const ButtonStyle = {
  render: () => ({
    template: hbs`
        <button type='button' class='btn btn-primary'>Primary Button</button>
        <button type='button' class='btn btn-secondary'>Secondary Button</button>
        <button type='button' class='btn btn-danger'>Cancel Button</button>
        <button type='button' class='btn btn-record'>Record Button</button>
    `,
  }),

  name: 'Button style',
};

export const ButtonIcon = {
  render: () => ({
    template: hbs`
        <button type='button' class='btn btn-icon'>{{svg-jar 'arrow-left'}}</button>
        <button type='button' class='btn btn-icon'>{{svg-jar 'arrow-right'}}</button>
        <button class='btn btn-icon btn-icon-text' type='button' >
            {{svg-jar 'settings-col-customizer'}} <span>Button icon + Text</span>
        </button>
    `,
  }),

  name: 'Button Icon',
};

export const ButtonSize = {
  render: () => ({
    template: hbs`
        <button type='button' class='btn btn-mini'>Mini Button</button>
        <button type='button' class='btn btn-small'>Small Button</button>
        <button type='button' class='btn btn-large'>Large Button</button>
    `,
  }),

  name: 'Button size',
};

export const BadgeButton = {
  render: () => ({
    template: hbs`
        {{#each themes as |theme| }}
            <UiComponents::UiBadgeButton 
                @wrapperClass 	    = {{wrapperClass}}
                @badgeText 		    = {{concat theme ' badge'}}
                @badgeClass		    = {{concat 'ember-badge-' theme}}
                @btnClass           = {{btnClass}}
                @btnAction		    = {{btnAction}}
                @tooltipText	    = {{tooltipText}}
                @tooltipClass 	    = {{tooltipClass}}
                @disableBtn		    = {{disableBtn}}
            />
        {{/each}}
    `,

    context: {
      themes: ['light', 'success', 'error', 'warning', 'grey'],
      btnClass: 'badge-btn-class',
      tooltipText: 'This is a sample tooltip',
      tooltipClass: 'info-tooltip-container',
      btnAction: () => {},
    },
  }),

  name: 'Badge button',
};
