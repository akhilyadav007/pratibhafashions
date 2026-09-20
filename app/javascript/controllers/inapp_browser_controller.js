import { Controller } from "@hotwired/stimulus"

// Razorpay's checkout always renders inside an iframe, even in redirect
// mode - only the *result* delivery changes with redirect: true, not the
// initial checkout UI (confirmed by reading checkout.js directly). Instagram
// and WhatsApp's in-app browsers sandbox iframes so they never get a
// working contentWindow, which is what "This browser is not supported"
// actually means there - no Razorpay setting can fix that from inside the
// WebView. The only real fix is getting the user into the system browser
// before they reach the pay button.
export default class extends Controller {
  static targets = ["androidMsg", "iosMsg", "androidButton", "copied"]

  connect() {
    if (!this.isInAppBrowser()) return

    this.element.hidden = false
    if (this.isAndroid()) {
      this.androidMsgTarget.hidden = false
      this.androidButtonTarget.hidden = false
    } else {
      this.iosMsgTarget.hidden = false
    }
  }

  isInAppBrowser() {
    const ua = navigator.userAgent || ""
    return /Instagram|FBAN|FBAV|FB_IAB|WhatsApp/i.test(ua) || /; ?wv\)/i.test(ua)
  }

  isAndroid() {
    return /Android/i.test(navigator.userAgent || "")
  }

  /* Android lets a WebView hand off to a named app via an intent: URL -
     this is the standard, documented way to force Chrome open from inside
     Instagram/WhatsApp's in-app browser. No equivalent exists on iOS. */
  openInChrome() {
    const target = window.location.href.replace(/^https?:\/\//, "")
    window.location.href = `intent://${target}#Intent;scheme=https;package=com.android.chrome;end`
  }

  copyLink() {
    navigator.clipboard?.writeText(window.location.href)
      .then(() => { this.copiedTarget.hidden = false })
      .catch(() => {})
  }
}
