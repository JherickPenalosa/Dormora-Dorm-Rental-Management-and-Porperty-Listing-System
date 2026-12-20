/*
  Dormora — Frontend File 58
  Destination: frontend/src/pages/PrivacyNoticePage.jsx (NEW FILE)

  Standalone, responsive DRAFT Privacy Notice page.
  - Uses Dormora's existing light/dark theme, header and footer.
  - Does not submit forms, collect data, activate registration, or change consent.
  - Do not publish this notice as final until the controller/contact,
    retention schedule, data sharing and approved proposal are reviewed.
*/

import { useEffect, useRef, useState } from "react";
import { Link } from "react-router-dom";
import {
  ArrowLeft,
  BookOpen,
  House,
  ArrowUp,
  CalendarDays,
  ChevronDown,
  ClipboardList,
  Clock3,
  Database,
  ExternalLink,
  FileText,
  Printer,
  Scale,
  Share2,
  TriangleAlert,
  Mail,
  Moon,
  ShieldCheck,
  Sun,
} from "lucide-react";
import illustration from "../assets/privacy-illustration.png";
import "../App.css";
import "../styles/pages/privacy-notice.css";

const SECTIONS = [
  { id: "overview", label: "Overview" },
  { id: "information", label: "Information we collect" },
  { id: "purposes", label: "Why we use information" },
  { id: "sharing", label: "Disclosure and services" },
  { id: "protection", label: "How information is protected" },
  { id: "retention", label: "Retention and deletion" },
  { id: "rights", label: "Your privacy rights" },
  { id: "contact", label: "Privacy contact" },
];

export default function PrivacyNoticePage({ darkMode = false, onToggleTheme }) {
  const [active, setActive] = useState(SECTIONS[0].id);
  const [expanded, setExpanded] = useState(false);
  const bar = useRef(null);

  useEffect(() => {
    const sections = SECTIONS.map(({ id }) => document.getElementById(id));
    let frame = 0;
    function update() {
      frame = 0;
      const distance = document.documentElement.scrollHeight - window.innerHeight;
      const fraction = distance > 0 ? Math.min(1, Math.max(0, window.scrollY / distance)) : 1;
      bar.current.style.transform = `scaleX(${fraction})`;
      const current = sections.findLast((section) => section.getBoundingClientRect().top <= 116);
      setActive(distance - window.scrollY < 2 ? sections.at(-1).id : (current || sections[0]).id);
    }
    function schedule() {
      if (!frame) frame = requestAnimationFrame(update);
    }
    const observer = new ResizeObserver(schedule);
    observer.observe(document.body);
    window.addEventListener("scroll", schedule, { passive: true });
    window.addEventListener("resize", schedule);
    update();
    return () => {
      cancelAnimationFrame(frame);
      observer.disconnect();
      window.removeEventListener("scroll", schedule);
      window.removeEventListener("resize", schedule);
    };
  }, []);

  return (
    <div id="privacy-top" className={`dormora ${darkMode ? "dark-mode" : "light-mode"} privacy-page`}>
      <header className="site-header">
        <div className="page-container header-content privacy-nav">
          <Link className="brand" to="/" aria-label="Dormora home">
            <House size={29} strokeWidth={2.5} />
            <span>Dormora</span>
          </Link>
          <nav className="privacy-nav-actions" aria-label="Privacy page navigation">
            <Link to="/">Home</Link>
            <Link to="/register" className="login-register-nav">Register</Link>
            <button
              className="theme-button"
              type="button"
              onClick={onToggleTheme}
              disabled={!onToggleTheme}
              aria-label={darkMode ? "Switch to light mode" : "Switch to dark mode"}
              title={darkMode ? "Switch to light mode" : "Switch to dark mode"}
            >
              {darkMode ? <Sun size={18} /> : <Moon size={18} />}
            </button>
          </nav>
        </div>
        <div className="privacy-progress" ref={bar} aria-hidden="true" />
      </header>

      <main className="privacy-main" id="main-content">
        <div className="page-container privacy-wrap">
          <div className="privacy-hero">
            <div>
              <div className="privacy-eyebrow"><ShieldCheck size={16} /> Transparency and security</div>
              <h1>Privacy Notice</h1>
              <p>
                Learn how Dormora plans to handle personal information when you create
                a renter or property-owner account and use rental management features.
              </p>
              <div className="privacy-metadata">
                <span><BookOpen size={15} /> Data Privacy Act of 2012 (RA 10173)</span>
                <span><CalendarDays size={15} /> Draft prepared November 5, 2026</span>
              </div>
              <button type="button" className="privacy-print" onClick={() => window.print()}>
                <Printer size={16} /> Print / Save as PDF
              </button>
            </div>
            <img src={illustration} alt="" />
          </div>

          <div className="privacy-draft" role="note">
            <TriangleAlert size={20} aria-hidden="true" />
            <div>
              <strong>Development draft — not yet ready for public consent</strong>
              <p>
                The identity and contact details of the responsible data controller,
                the precise retention schedule, and final data-sharing arrangements
                must be confirmed before public registration is enabled.
              </p>
            </div>
          </div>

          <div className="privacy-layout">
            <nav className="privacy-sidebar" aria-label="Privacy Notice contents">
              <h2>On this page</h2>
              <button type="button" aria-expanded={expanded} aria-controls="privacy-links"
                onClick={() => setExpanded(!expanded)}>
                On this page <ChevronDown size={18} />
              </button>
              <div id="privacy-links">
                {SECTIONS.map(({ id, label }, index) => (
                  <a href={`#${id}`} key={id} aria-current={active === id ? "location" : undefined}
                    onClick={() => setExpanded(false)}>
                    <span aria-hidden="true">{String(index + 1).padStart(2, "0")}</span>
                    {label}
                  </a>
                ))}
                <a href="#privacy-top" onClick={() => setExpanded(false)}>
                  <ArrowUp size={16} /> Back to top
                </a>
              </div>
            </nav>

            <article className="privacy-document" aria-label="Dormora Privacy Notice draft">
              <section id="overview" className="privacy-section" tabIndex={-1}>
                <h2><FileText size={22} aria-hidden="true" />01. Overview</h2>
                <p>
                  Dormora is a web-based rental management and property listing
                  project for renters and property owners aged 18 or older. This
                  notice explains the personal information needed to register,
                  verify an account, protect access, and provide the planned
                  rental-management services.
                </p>
                <p>
                  Before submitting a real registration form, users must be able to
                  read this notice and make a separate, affirmative privacy-consent
                  choice. Consent is not recorded merely by viewing this page.
                </p>
              </section>

              <section id="information" className="privacy-section" tabIndex={-1}>
                <h2><Database size={22} aria-hidden="true" />02. Information we collect</h2>
                <p>Depending on the features you use, Dormora's planned data includes:</p>
                <ul>
                  <li><strong>Identity:</strong> ID number, first/middle/family name, name extension, birthdate and age eligibility.</li>
                  <li><strong>Contact and address:</strong> email, purok/street, barangay, city/municipality, province, country and ZIP code.</li>
                  <li><strong>Account and security:</strong> username, protected password and recovery-answer hashes, email-verification records, consent timestamp, account status, IP address, browser information and security event logs.</li>
                  <li><strong>Renter preferences:</strong> preferred rental type, area, maximum monthly budget and target move-in date, if provided.</li>
                  <li><strong>Property-owner details:</strong> property type, area, expected monthly rent and availability date, if provided.</li>
                  <li><strong>Service records:</strong> property listings, applications, agreements and rental-management records when those features become available.</li>
                </ul>
                <p>
                  Dormora does not include online payment processing in its current
                  project scope. The exact field requirements will be reconciled
                  with the approved project proposal before registration is enabled.
                </p>
              </section>

              <section id="purposes" className="privacy-section" tabIndex={-1}>
                <h2><ClipboardList size={22} aria-hidden="true" />03. Why we use information</h2>
                <ul>
                  <li>Create and verify accounts, confirm age eligibility and distinguish renter from property-owner access.</li>
                  <li>Help renters organize rental-related information and help owners manage their authorized property listings.</li>
                  <li>Send email verification codes, account-recovery messages and relevant security notifications.</li>
                  <li>Prevent abuse, investigate suspicious requests and maintain security audit records.</li>
                  <li>Record when consent was given and respond to account or privacy requests.</li>
                </ul>
                <p>
                  Registration consent must be explicit and is unchecked by default.
                  Some processing may later rely on another applicable legal basis;
                  that basis must be identified before deployment where relevant.
                </p>
              </section>

              <section id="sharing" className="privacy-section" tabIndex={-1}>
                <h2><Share2 size={22} aria-hidden="true" />04. Disclosure and external services</h2>
                <p>
                  Authorized application roles may access information needed for
                  their permitted features. If an owner publishes a property
                  listing, information intentionally included in that listing may
                  be visible to prospective renters; private account credentials
                  and recovery answers are not intended for listing display.
                </p>
                <p>
                  Dormora's development setup includes Google reCAPTCHA v2 for
                  automated-request protection and Gmail SMTP for registration
                  emails. Those services process data needed to provide their
                  respective functions under their own terms. PostgreSQL stores
                  application records. Any hosting provider, additional recipients,
                  and cross-border transfers must be reviewed before deployment.
                </p>
                <p>
                  This draft does not authorize the sale of personal data or
                  unrelated marketing use. Any proposed new purpose or recipient
                  must be reviewed and disclosed first.
                </p>
              </section>

              <section id="protection" className="privacy-section" tabIndex={-1}>
                <h2><ShieldCheck size={22} aria-hidden="true" />05. How information is protected</h2>
                <p>
                  The backend is being developed with server-side validation,
                  password and recovery-answer hashing, protected OTP records,
                  CSRF protection, CAPTCHA, access restrictions, request limits and
                  security logging. Verification codes are intended to expire and
                  be single-use. The project must also use HTTPS and appropriate
                  operational safeguards before public deployment.
                </p>
                <p>
                  These are development controls, not a claim that every security
                  requirement has passed production testing. No internet-connected
                  service can guarantee absolute security.
                </p>
              </section>

              <section id="retention" className="privacy-section" tabIndex={-1}>
                <h2><Clock3 size={22} aria-hidden="true" />06. Retention and deletion</h2>
                <p>
                  Account, rental and security records should be retained only
                  for documented, legitimate purposes and applicable obligations.
                  Short-lived OTPs expire under the current three-minute policy,
                  but database record cleanup is a separate process that still
                  requires verification.
                </p>
                <div className="privacy-pending">
                  <strong>Retention schedule — confirmation required</strong>
                  <p>
                    Before launch, specify the actual retention periods for active
                    accounts, unverified registrations, security logs, rental
                    records and backups, together with deletion procedures.
                    No specific retention duration is represented as finalized here.
                  </p>
                </div>
              </section>

              <section id="rights" className="privacy-section" tabIndex={-1}>
                <h2><Scale size={22} aria-hidden="true" />07. Your privacy rights</h2>
                <p>
                  Subject to applicable conditions under RA 10173, data subjects
                  may request information about processing, access and correction,
                  object to certain processing, and request blocking or erasure.
                  Other applicable rights include data portability, damages and
                  filing a complaint with the National Privacy Commission.
                </p>
                <p>
                  The procedure for submitting and validating requests must be
                  published together with the finalized privacy contact.
                  For official guidance, see the{" "}
                  <a href="https://privacy.gov.ph/data-subject-rights/" target="_blank" rel="noopener noreferrer">
                    National Privacy Commission's data-subject rights page
                    <ExternalLink size={14} aria-hidden="true" />
                  </a>.
                </p>
              </section>

              <section id="contact" className="privacy-section" tabIndex={-1}>
                <h2><Mail size={22} aria-hidden="true" />08. Privacy contact</h2>
                <p>
                  The responsible personal information controller and a working
                  privacy contact channel must be identified before Dormora accepts
                  real registrations.
                </p>
                <div className="privacy-contact">
                  <Mail size={21} aria-hidden="true" />
                  <div>
                    <strong>Contact details pending confirmation</strong>
                    <span>Controller/representative: to be designated</span>
                    <span>Privacy email/contact channel: to be provided</span>
                  </div>
                </div>
                <p>
                  Users may consult the{" "}
                  <a href="https://privacy.gov.ph/" target="_blank" rel="noopener noreferrer">
                    National Privacy Commission website
                    <ExternalLink size={14} aria-hidden="true" />
                  </a>{" "}
                  for official information about privacy rights and complaints.
                </p>
              </section>

              <div className="privacy-bottom-actions">
                <Link to="/register" className="privacy-back">
                  <ArrowLeft size={17} /> Back to registration
                </Link>
                <span>Reading this draft does not constitute consent.</span>
                <a href="#privacy-top"><ArrowUp size={16} /> Back to top</a>
              </div>
            </article>
          </div>
        </div>
      </main>

      <footer className="site-footer">
        <div className="page-container login-footer-content">
          <span>© 2026 Dormora. All rights reserved.</span>
          <Link to="/">Back to Home</Link>
        </div>
      </footer>

    </div>
  );
}
