module.exports = {
  name: 'save_report',
  description: 'Save the finished report. Called by the system, not by the AI.',
  required: true,
  final: true,
  exposed: false,
  async run(ctx) {
    await ctx.services.saveReport(ctx.state);
    return { saved: true };
  },
  summarize: () => 'Report saved',
};
