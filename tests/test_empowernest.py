"""
test_empowernest.py

Run: python3 -m unittest -v test_empowernest.py
"""
import os
import unittest
from urllib.parse import urlparse

from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.support.ui import WebDriverWait

BASE_URL = os.environ.get("BASE_URL", "http://localhost:3000")


class EmpowerNestTests(unittest.TestCase):
    def setUp(self):
        options = webdriver.ChromeOptions()
        options.add_argument("--window-size=1440,1000")
        if os.environ.get("CI"):
            options.add_argument("--headless=new")
            options.add_argument("--disable-dev-shm-usage")
        self.driver = webdriver.Chrome(options=options)
        self.wait = WebDriverWait(self.driver, 20)
        self.driver.get(BASE_URL)
        self.wait.until(EC.visibility_of_element_located((By.TAG_NAME, "h1")))


    def tearDown(self):
        self.driver.quit()


    def test_1_homepage_heading(self):
        # TC1: The landing page displays its expected heading.
        heading = self.driver.find_element(By.TAG_NAME, "h1")
        self.assertEqual(heading.text.strip(), "Welcome to EmpowerNest")


    def test_2_hero_action_links(self):
        # TC2: Primary landing-page actions have the correct destinations.
        started = self.driver.find_element(By.LINK_TEXT, "Get Started")
        login = self.driver.find_element(By.LINK_TEXT, "Login")
        self.assertEqual(urlparse(started.get_attribute("href")).path, "/signup")
        self.assertEqual(urlparse(login.get_attribute("href")).path, "/login")


    def test_3_feature_card_headings(self):
        # TC3: All six published feature names are present.
        expected = {
            "Real-Time Conflict Maps", "Data-Driven Insights",
            "Charitable Initiatives", "Discussion Forums",
            "Educational Resources", "Alerts and Notifications",
        }
        found = {element.text.strip() for element in self.driver.find_elements(By.CSS_SELECTOR, "h3")}
        self.assertTrue(expected.issubset(found), f"Missing: {list(expected - found)}")


    def test_4_about_section(self):
        # TC4: Finding the explanation section and its description render.
        heading = self.driver.find_element(By.XPATH, "//h2[normalize-space()='What is EmpowerNest?']")
        self.assertTrue(heading.is_displayed())
        description = heading.find_element(By.XPATH, "following-sibling::p[1]")
        self.assertIn("real-time information", description.text)


    def test_5_bottom_call_to_action(self):
        # TC5: The final call-to-action points to signup.
        self.assertTrue(self.driver.find_element(By.XPATH,
            "//h2[normalize-space()='Ready to Make a Difference?']").is_displayed())
        link = self.driver.find_element(By.LINK_TEXT, "Join Us Now")
        self.assertEqual(urlparse(link.get_attribute("href")).path, "/signup")


    def test_6_signup_link_click(self):
        # TC6: Clicking 'Get Started' changes the browser route to /signup.
        self.driver.find_element(By.LINK_TEXT, "Get Started").click()
        self.wait.until(EC.url_contains("/signup"))
        self.assertEqual(urlparse(self.driver.current_url).path, "/signup")


    def test_7_login_link_click(self):
        # TC7: Clicking 'Login' changes the browser route to /login.
        self.driver.find_element(By.LINK_TEXT, "Login").click()
        self.wait.until(EC.url_contains("/login"))
        self.assertEqual(urlparse(self.driver.current_url).path, "/login")


    def test_8_responsive_feature_layout(self):
        # TC8: At mobile width, the six feature headings remain in the DOM.
        self.driver.set_window_size(390, 844)
        expected = ["Real-Time Conflict Maps", "Data-Driven Insights",
                    "Charitable Initiatives", "Discussion Forums",
                    "Educational Resources", "Alerts and Notifications"]
        for label in expected:
            with self.subTest(feature=label):
                element = self.driver.find_element(By.XPATH, f"//h3[normalize-space()='{label}']")
                self.assertTrue(element.is_displayed())


if __name__ == "__main__":
    unittest.main(verbosity=2)
