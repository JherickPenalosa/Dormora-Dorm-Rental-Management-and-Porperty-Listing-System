import "@fontsource-variable/plus-jakarta-sans";
import { Link } from "react-router-dom";
import { useState } from "react";
import {
  ArrowRight,
  ArrowUp,
  BedDouble,
  Building2,
  CalendarDays,
  Calculator,
  CheckCircle2,
  Coins,
  House,
  MapPin,
  Search,
  Wallet,
} from "lucide-react";

import Navbar from "../components/Navbar";
import Footer from "../components/Footer";
import dashboardImage from "../assets/dormora-hero-laptop.png";
import riverside from "../assets/featured-rentals/riverside_dormitory.png";
import maple from "../assets/featured-rentals/maple_residences.jpg";
import central from "../assets/featured-rentals/central_stay_dorm.png";
import "../App.css";

// Illustrative sample listings; these are not verified photographs of actual Dormora properties.
// The landing-page cards are previews only, not connected to the live listings API.
const sampleRentals = [
  {
    id: 1,
    name: "Riverside Dormitory",
    location: "Near the university",
    price: 4500,
    type: "Shared room",
    image: riverside,
    imageAlt: "Sample shared dormitory bedroom with bunk beds",
  },
  {
    id: 2,
    name: "Maple Residences",
    location: "City center",
    price: 5000,
    type: "Private room",
    image: maple,
    imageAlt: "Illustrative modern private rental room with a bed and desk",
  },
  {
    id: 3,
    name: "Central Stay Dorm",
    location: "Near public transport",
    price: 4800,
    type: "Dormitory",
    image: central,
    imageAlt: "Sample furnished dormitory room with a study area",
  },
];

function LandingPage({ darkMode, onToggleTheme }) {
  // App.jsx controls the theme.
  // This page only manages its own mobile navigation.
  const [menuOpen, setMenuOpen] = useState(false);

  function closeMenu() {
    setMenuOpen(false);
  }

  return (
    <div className={darkMode ? "dormora landing dark-mode" : "dormora landing light-mode"}>
      {/* SECTION 1: REUSABLE NAVBAR */}
      <Navbar
        darkMode={darkMode}
        menuOpen={menuOpen}
        onToggleTheme={onToggleTheme}
        onToggleMenu={() => setMenuOpen(!menuOpen)}
        onCloseMenu={closeMenu}
      />

      <main>
        {/* SECTION 2: HERO */}
        <section className="hero-section" id="home">
          <div className="page-container hero-layout">
            <div className="hero-text">
              <span className="eyebrow">
                For renters and property owners aged 18+
              </span>

              <h1>
                Find your space.
                <span> Track your rent.</span>
              </h1>

              <p>
                Browse dorms, contact property owners, and keep track of rent payments and due dates in one place.
              </p>

              <div className="hero-buttons">
                <a className="button button-primary" href="#featured-rentals">
                  <Search size={19} />
                  Explore Rentals
                </a>

                <a className="button button-outline" href="#features">
                  See Our Features
                  <ArrowRight size={18} />
                </a>
              </div>

              <div className="hero-highlights">
                <span>
                  <CheckCircle2 size={17} />
                  Personal rent tracking
                </span>
                <span>
                  <CheckCircle2 size={17} />
                  Owner-managed listings
                </span>
              </div>
            </div>

            <div className="hero-preview">
              <img
                src={dashboardImage}
                className="hero-laptop-image"
                alt="Dormora rent dashboard displayed on a laptop"
              />
            </div>
          </div>
        </section>

        <div className="landing-details">
          {/* SECTION 3: FEATURES */}
          <section className="features-section page-container" id="features">
            <div className="feature-grid">
              <article className="feature-card">
                <div className="feature-icon">
                  <House size={25} />
                </div>
                <div>
                  <h3>Dorm Discovery</h3>
                  <p>
                    Browse available places with owner-submitted photos and details.
                  </p>
                </div>
              </article>

              <article className="feature-card">
                <div className="feature-icon">
                  <CalendarDays size={25} />
                </div>
                <div>
                  <h3>Rent Tracker</h3>
                  <p>
                    Track due dates, recorded payments, and remaining balances.
                  </p>
                </div>
              </article>

              <article className="feature-card">
                <div className="feature-icon">
                  <Coins size={25} />
                </div>
                <div>
                  <h3>Deposit Tracker</h3>
                  <p>
                    Keep a private record of your deposit and its return status.
                  </p>
                </div>
              </article>

              <article className="feature-card">
                <div className="feature-icon">
                  <Calculator size={25} />
                </div>
                <div>
                  <h3>Move-in Estimator</h3>
                  <p>
                    Estimate advance rent, deposits, and initial moving costs.
                  </p>
                </div>
              </article>
            </div>
          </section>

          {/* SECTION 4: FEATURED RENTALS */}
          <section
            className="rentals-section page-container"
            id="featured-rentals"
          >
            <div className="section-heading">
              <div>
                <h2>Featured Rentals</h2>
                <p>
                  These sample listings show how rooms and monthly rates appear on Dormora.
                </p>
              </div>
            </div>

            <div className="rental-grid">
              {sampleRentals.map((rental) => (
                <article className="rental-card" key={rental.id}>
                  <div className="rental-image">
                    {/* Preserve the original placeholder if an image cannot load. */}
                    <BedDouble size={43} strokeWidth={1.4} aria-hidden="true" />
                    <span>Photo preview</span>
                    <img
                      src={rental.image}
                      alt={rental.imageAlt}
                      loading="lazy"
                      decoding="async"
                      onError={(event) => {
                        event.currentTarget.style.display = "none";
                      }}
                    />
                    <span className="rental-type">{rental.type}</span>
                  </div>

                  <div className="rental-details">
                    <h3>{rental.name}</h3>
                    <p>
                      <MapPin size={15} />
                      {rental.location}
                    </p>
                    <strong>
                      ₱{rental.price.toLocaleString("en-PH")}
                      <small> / month</small>
                    </strong>
                  </div>
                </article>
              ))}
            </div>
          </section>

          {/* SECTION 5: HOW DORMORA WORKS */}
          <section
            className="how-section page-container"
            id="how-it-works"
          >
            <div className="section-heading">
              <div>
                <h2>How Dormora Works</h2>
              </div>
            </div>

            <div className="role-grid">
              <article className="role-card renter-role">
                <div className="role-icon">
                  <Wallet size={30} />
                </div>
                <div>
                  <h3>For Renters</h3>
                  <ol>
                    <li>Compare rooms, locations, and monthly rent.</li>
                    <li>Send an inquiry and discuss details with the owner.</li>
                    <li>Once assigned a room, check due dates and payments.</li>
                  </ol>
                </div>
              </article>

              <article className="role-card owner-role">
                <div className="role-icon">
                  <Building2 size={30} />
                </div>
                <div>
                  <h3>For Property Owners</h3>
                  <ol>
                    <li>List your property with photos, rates, and availability.</li>
                    <li>Review inquiries and assign rooms to renters.</li>
                    <li>Record rent payments and check outstanding balances.</li>
                  </ol>
                </div>
              </article>
            </div>
          </section>

          {/* SECTION 6: ABOUT BANNER */}
          <section className="about-section page-container" id="about">
            <div className="about-banner">
              <div>
                <h2>Find a room or list your property.</h2>
                <p>Join Dormora to manage your rental from the first inquiry to monthly rent.</p>
              </div>
              <div className="account-links">
                <Link className="button button-white" to="/register">Create an account</Link>
                <Link to="/login">Log In</Link>
              </div>
            </div>
            <a className="back-top" href="#home">Back to Top <ArrowUp size={16} /></a>
          </section>
        </div>
      </main>

      {/* SECTION 7: REUSABLE FOOTER */}
      <Footer />
    </div>
  );
}

export default LandingPage;
