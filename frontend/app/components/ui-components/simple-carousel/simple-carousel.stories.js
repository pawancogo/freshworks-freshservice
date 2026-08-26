import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'ui-components/simple-carousel',
  component: 'UiComponentsSimpleCarousel',
};

export const Default = {
  render: (args) => {
    return {
      template: hbs`
                <UiComponents::SimpleCarousel
                  @carouselSize={{this.carouselSize}}
                  @carouselTimeInS={{this.carouselTimeInS}}
                  @restartOnSet={{this.restartOnSet}}
                  as |sc|
                >
                  <div>
                    <p>
                      Current Carousel is {{sc.currentTab}}
                      <br>
                      rendered UI is passed as child components that consume simple carousel API
                    </p>
                    <br><br>
                  </div>
                  <div>
                      {{#each (range 0 this.carouselSize) as |value|}}
                          <button class='btn {{if (eq value sc.currentTab) 'active' ''}}'  {{on 'click' (fn sc.setCurrentTab value)}}>{{value}}</button>
                      {{/each}}
                  </div>
                </UiComponents::SimpleCarousel>
`,

      context: {
        ...args,
      },
    };
  },

  name: 'Default',

  argTypes: {
    carouselSize: {
      description: 'The size of the carousel',

      type: 'number',
    },

    carouselTimeInS: {
      description:
        'The time after which the carousel should move to next slide automatically, expressed in seconds',

      type: 'number',
    },

    restartOnSet: {
      description:
        'Make the timer start from 0, when current slide is set using the setCurrentTab method',

      type: 'boolean',
    },
  },

  args: {
    carouselSize: 5,
    carouselTimeInS: 2,
    restartOnSet: true,
  },
};
