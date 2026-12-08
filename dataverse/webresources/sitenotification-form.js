/*
 * Site Notification main form: schedule sanity checks.
 * Web resource: mpp_/sitenotifications/form.js   Handler: MPP.SiteNotificationForm.onLoad (pass execution context)
 *
 * Field errors (control.setNotification) block saving; the "already over" message is a non-blocking warning.
 */
var MPP = window.MPP || {};
MPP.SiteNotificationForm = (function () {
  'use strict';

  var FIELDS = ['mpp_starton', 'mpp_endon', 'mpp_eventon'];
  var WARN_ID = 'mpp_schedule_past';

  function value(fc, name) {
    var a = fc.getAttribute(name);
    return a ? a.getValue() : null;
  }

  function setError(fc, name, id, message) {
    var c = fc.getControl(name);
    if (!c) return;
    if (message) c.setNotification(message, id); else c.clearNotification(id);
  }

  function validate(fc) {
    var start = value(fc, 'mpp_starton');
    var end = value(fc, 'mpp_endon');
    var evt = value(fc, 'mpp_eventon');
    var now = new Date();

    setError(fc, 'mpp_endon', 'mpp_end_order',
      end && start && end <= start ? 'End must be after Start. (Check AM/PM.)' : null);

    setError(fc, 'mpp_eventon', 'mpp_event_order',
      evt && start && evt < start ? 'Event Time is before Start, so the countdown would only ever show "now". (Check AM/PM.)'
      : evt && end && evt > end ? 'Event Time is after End, so the notification disappears before the countdown finishes.'
      : null);

    // Non-blocking: saving something that will never be shown is allowed (e.g. editing history), but flag it.
    if (end && end <= now && end > (start || new Date(0))) {
      fc.ui.setFormNotification('End is in the past, so this notification won’t be shown on the site.', 'WARNING', WARN_ID);
    } else {
      fc.ui.clearFormNotification(WARN_ID);
    }
  }

  function onLoad(executionContext) {
    var fc = executionContext.getFormContext();
    FIELDS.forEach(function (name) {
      var a = fc.getAttribute(name);
      if (a) a.addOnChange(function () { validate(fc); });
    });
    validate(fc);
  }

  return { onLoad: onLoad };
})();
