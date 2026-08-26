import { hbs } from 'ember-cli-htmlbars';

export default {
  title: 'Components/DownvoteThankyouBanner',
  component: 'DownvoteThankyouBanner',
  argTypes: {
    canShowFeedbackThankyouBanner: { control: 'boolean' },
  },
};

const Template = (args) => ({
  template: hbs`<AppComponents::DownvoteThankyouBanner @canShowFeedbackThankyouBanner={{this.canShowFeedbackThankyouBanner}} />`,
  context: args,
});

export const Default = Template.bind({});
Default.args = {
  canShowFeedbackThankyouBanner: true,
};

export const HiddenBanner = Template.bind({});
HiddenBanner.args = {
  canShowFeedbackThankyouBanner: false,
};
