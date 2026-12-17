const AgentTrace = require('../models/AgentTrace');
const ChatMessage = require('../models/ChatMessage');
const Feedback = require('../models/Feedback');

async function deleteReportData(reportIds) {
  await Promise.all([
    AgentTrace.deleteMany({ reportId: { $in: reportIds } }),
    ChatMessage.deleteMany({ reportId: { $in: reportIds } }),
    Feedback.deleteMany({ reportId: { $in: reportIds } }),
  ]);
}

module.exports = { deleteReportData };
