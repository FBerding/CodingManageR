# Introduction to CodingManageR

## 1 Welcome

**CodingManageR** helps researchers, teachers, and students run
qualitative text coding projects in a web browser. After you open the
app, you do not need any R coding skills. You set up projects, train
coders, and collect ratings with simple clicks.

This guide follows the four main steps of a coding project:

| Part | Focus | Main audience |
|:---|:---|:---|
| **Part 1: Initial Setup (Section 3)** | Change the admin password and add **sources**, **coding scales**, and **case texts** | Project lead / Administrator |
| **Part 2: Category Development (Section 4)** | Create reliability sessions without pre-existing gold standards, blind-code identical texts, inspect agreement metrics, and promote unanimous cases as gold standards | Project lead & Coders |
| **Part 3: The Coding Process (Section 5)** | Add **new users**, complete **2. Training**, and record live codings in **3. Coding** | Project lead & Coders |
| **Part 4: Further Admin Tools (Section 6)** | Check team quality, fix ratings, export data, upload CSV files, and check the database | Project lead / Administrator |

Have you not installed CodingManageR yet? Read the installation guide
first:

``` r

vignette("CodingManageR", package = "CodingManageR")
```

> **AI-Assisted Development Notice:** This vignette, the
> **CodingManageR** package source code, and all built-in demonstration
> examples (coding scales, reference sources, and classroom case texts)
> were generated with the assistance of AI.

------------------------------------------------------------------------

## 2 Before You Begin

### 2.1 Key Terms in Plain English

If you are new to text coding, these seven terms will help you
understand the app:

| Term in the App | Plain-English Meaning |
|:---|:---|
| **Coding Scale** (or *Dimension*) | A rating rule with ordered whole numbers starting at `0`. Example: `0` = not present, `1` = partly present, `2` = clearly present. |
| **Case Text** | One single text that a coder reads and rates. Examples are a classroom observation transcript, a student essay, or a reflection journal entry. |
| **Source** | A bibliographic or project reference for a text, a coding scale/manual, or a rating itself. A **Text Source** documents where a case text originated. A **Coding Source** documents not only where the coding scale, manual, or study protocol came from, but can also specify where the **coding (the rating/evaluation of a text) itself originated**—for example, an external study, expert consensus panel, or published benchmark dataset. |
| **Reliability Session / Development** (`1. Development`) | A structured calibration session for testing new or revised categories **without pre-existing codings or gold standards**. All participating coders independently (blindly) rate the exact same text sample to evaluate category quality and optionally promote unanimous cases as gold standards. |
| **Gold Standard** (Reference Case) | A case text with an agreed reference score. Together with other already-coded cases for a category, these reference cases allow coders to practice and verify agreement in **2. Training**. |
| **Inter-Rater Reliability** | A statistical measure of agreement among raters (which can involve two or more coders). In **1. Development**, it measures category consistency across multiple raters; in **2. Training**, reliability is calculated across **all already-coded reference cases available for a category**. |
| **Access Token** | The personal password that a user enters together with their username to sign in. |

### 2.2 Launching the App and Switching Language

To start a clean local project on your computer, open R or RStudio and
run:

``` r

CodingManageR::run_app_local(sqlite_path = "my_project.sqlite")
```

If your university or team hosts CodingManageR on a server, open the web
link from your administrator in a browser.

> **Quick Tip — Want to Practice First?** You can test the app with
> sample scales, example texts, and demo accounts before you start your
> own project. Run:
> `CodingManageR::run_app_local(sqlite_path = "demo_project.sqlite", empty = FALSE)`

> **Working on Multiple Local Projects?** In Local Mode, the app stores
> each project in its own **SQLite** file (a single local database file
> on your computer). Use a different file name for each study, such as
> `CodingManageR::run_app_local(sqlite_path = "study_a.sqlite")` and
> `CodingManageR::run_app_local(sqlite_path = "study_b.sqlite")`. Always
> stop the app before you copy, rename, or archive a `.sqlite` file. See
> [`vignette("CodingManageR", package = "CodingManageR")`](https://fberding.github.io/CodingManageR/articles/CodingManageR.md)
> for folder and backup tips.

You can switch the language between **English** and **German** on the
sign-in screen or in the top-right header. Your work stays safe when you
switch.

### 2.3 Built-In Interactive Walkthrough (`Getting Started`)

You do not need to keep this guide open while you learn the app. After
you sign in, click **Getting Started** (*Erste Schritte*) in the
top-right header. It opens an interactive step-by-step tour inside the
app:

- **Role-Aware Guided Tracks:** Administrators get a **4-part, 15-step**
  tour that begins on the **License** tab and matches Parts 1, 2, 3, and
  4 of this guide (license & setup, category development, coding
  process, and admin tools). Standard coders get a **2-part, 6-step**
  tour covering **License**, **1. Development**, and the coding process
  (**Dashboard**, **2. Training**, and **3. Coding**).
- **Automatic Navigation:** When you click Next or Back, the tour
  highlights each control with a short tip. It also opens the right tab
  for you automatically.
- **Keyboard & Live Language Support:** Use the **Left/Right Arrow**
  keys to move through steps. Press **Esc** to close the tour. If you
  switch between English and German in the header, every tip translates
  right away.

------------------------------------------------------------------------

## 3 Part 1: Initial Setup of the App

Follow these four steps in order for every new project. Create **Sources
-\> Scales -\> Case Texts** in this sequence so every dropdown menu is
ready when you need it.

### 3.1 Sign In as Administrator and Change the Default Password

1.  Open the sign-in screen (see Figure 1) and enter the default admin
    login:
    - **Username:** `admin`
    - **Access Token:** `geheim123`
2.  Click **Sign In**. Immediately after signing in, CodingManageR opens
    the leftmost **License** tab showing the verbatim English GNU
    General Public License Version 3 (GPL-3). Click **Continue to
    Dashboard** (or select any workspace tab in the top bar) to begin
    working.
3.  Open the **Admin Console** tab in the top bar. Stay on the first
    subtab, **User Management**.
4.  Click the edit button next to `admin`, enter a strong personal
    password (leave the field blank only when keeping the existing
    password unchanged), note it down safely, and save.

> **Why this matters & no password recovery:** Every new database starts
> with the same default admin password—change it first to protect your
> project. All passwords are stored irreversibly encrypted via the
> `sodium` package (Argon2id); any legacy plaintext passwords from older
> databases are automatically converted to `sodium` hashes on the user’s
> first sign-in. **Important:** There is currently no forgotten-password
> recovery system, so administrators must write down and store their
> passwords securely before saving.

![CodingManageR sign-in screen with username field, masked access token
input, Sign In button, and English/German language
selector.](figures/01-login.png)

Figure 1: Sign-in screen with username and access token inputs and the
English/German language selector in the card header.

### 3.2 Step 1: Define Sources (`Sources Directory`)

Before you add texts or start live coding, create at least two sources:
one **Text Source** (where your case texts come from) and one **Coding
Source** (which documents the coding scale/manual or study protocol
**and/or** where the ratings/codings of the texts themselves
originated).

1.  In **Admin Console**, open the **Sources Directory** subtab (see
    Figure 2).
2.  Click the button to add a new source and fill in three fields:
    - **Short Reference** (for example `Example1` or `Example2`): a
      short name for dropdown menus and badges.
    - **Full Reference / Citation**: the full citation or project
      description.
    - **License / Usage Rights**: pick a standard license (such as
      `CC-BY 4.0`, `CC0`, or `GPL-3.0`), or choose custom to type your
      own license text.
3.  Click Save. Repeat this for each text collection, coding manual, or
    external rating provenance in your project. Note the numeric
    **`ID`** shown in the first column of the table—you will need it as
    `source_id` when uploading case texts via CSV (see Section 3.4.1).

> **Have many sources in a spreadsheet?** You can upload them all at
> once with a CSV template (see Section 6.4).

![Admin Console Sources Directory subtab listing scientific sources with
short references, full citations, license badges, and edit
controls.](figures/06-admin-sources.png)

Figure 2: Admin Console — Sources Directory for adding and managing text
corpora, citations, and coding protocol licenses.

### 3.3 Step 2: Define Coding Scales (`Scales Management`)

Next, create the rating scales that your coders will use.

1.  In **Admin Console**, open the **Scales Management** subtab (see
    Figure 3).
2.  Click the button to create a new scale and fill in:
    - **Short Label** (for example `CogAct` or `Feedback`): a short
      label for tables and charts.
    - **Scale Name**: the full title shown to coders.
    - **General Coding Description**: a short rule explaining what
      coders should look for.
    - **Maximum Value (`max_value`)**: the highest score on the scale.
      Every scale starts at `0`. For example, `max_value = 3` creates
      four levels: `0`, `1`, `2`, and `3`.
    - **Level Descriptions / Anchor Examples (`0` up to `max_value`)**:
      write a clear explanation for each number. Coders see this text
      live when they move the rating slider.
3.  Click Save. Repeat this for any other scales.

> **Important Rule:** You can edit text descriptions at any time later.
> However, **`max_value` is locked after you create the scale**. This
> protects saved ratings so scores never change their meaning.

![Admin Console Scales Management subtab listing coding scales with
short labels, score ranges from 0 to max_value, and
descriptions.](figures/07-admin-scales.png)

Figure 3: Admin Console — Scales Management showing configured ordinal
coding scales, value ranges, and anchor definitions.

### 3.4 Step 3: Add Case Texts and Link Sources

Now add your case texts to the database and link each text to its
source.

#### 3.4.1 Adding Texts in Bulk via CSV (Recommended)

A **CSV** file is a simple table file that you can edit in Excel or
LibreOffice.

1.  Open **Admin Console -\> Data & Import/Export**.
2.  Go to the upload area for **Case Texts (`texts`)** and click
    **Download CSV Template**. This gives you an empty file with the
    exact column names (`text_id;text;source_id`).
3.  Paste your texts into the `text` column and enter the matching
    **`source_id`** number in the `source_id` column. You can also add
    your own `text_id` numbers if you want.
    - **Important (`source_id` must match an existing source):** Every
      `source_id` value in your CSV file **must exactly match the
      numeric `ID` of a source that has already been created in the
      database**. If a `source_id` does not exist in the `sources`
      table, the app’s foreign-key integrity check will reject the
      upload to prevent broken links.
    - **Where to find the source IDs:** Open **Admin Console -\> Sources
      Directory** (see Figure 2) and look at the very first column
      titled **`ID`** next to each registered source (for example `1`,
      `2`, `3`). Alternatively, you can download the `sources` table
      under **Admin Console -\> Data & Import/Export -\> Raw Table
      Backups** and read the exact `source_id` column directly in your
      spreadsheet editor.
4.  Save the file as **UTF-8 CSV** (UTF-8 keeps special characters like
    German umlauts intact) with a **semicolon (`;`)** as the column
    separator. Upload the file in the same area.
5.  Check the preview table and confirm the import.

#### 3.4.2 Inspecting Texts and Assigning Sources in the Table

1.  Open **Admin Console -\> Case Texts & Source Assignment** (see
    Figure 4).
2.  Use the search box to find texts by content, ID, or source. The
    table shows 25 rows per page.
3.  Click the source button on any row to assign or change its **Text
    Source**.

![Admin Console Case Texts and Source Assignment subtab showing a
searchable, paginated table of case texts and their assigned text
sources.](figures/08-admin-texts.png)

Figure 4: Admin Console — Case Texts & Source Assignment with searchable
pagination and per-case source linking.

#### 3.4.3 Preparing Reference Cases for Training

To use **2. Training**, the database needs already-coded reference cases
for that category—this includes dedicated **gold standards**
(`typ = gold_standard`) as well as completed field codings
(`typ = kodierung` / `field`). Try to ensure at least one coded
reference text exists for every level from `0` to `max_value`.

You have three easy ways to add reference cases:

- **Option A (Promote from `1. Development` — recommended for new
  categories):** Validate new categories together in a reliability
  session under **1. Development**, then promote all cases with 100%
  agreement (from at least 2 coders) directly to gold standards with one
  admin click (see Section 4.4).
- **Option B (Inside the app):** Sign in as admin, open **3. Coding**,
  and rate a starter set of example texts yourself.
- **Option C (CSV upload):** Open **Data & Import/Export** and download
  the template for **Ratings & Gold Standard (`user_ratings`)**. Enter
  your reference ratings (making sure `source_id` matches an existing
  `ID` from **Sources Directory**), then upload the file.

### 3.5 Part 1 Checklist — Ready for Development and Your Team?

Default `admin` password changed.

At least one **Text Source** and one **Coding Source** created in
**Sources Directory** (and their numeric `ID` values noted).

All **Coding Scales** created with clear descriptions for levels `0` to
`max_value`.

**Case Texts** uploaded with valid `source_id` values matching **Sources
Directory** and linked to their sources.

Optional (if not starting with a reliability session in Part 2):
Already-coded reference cases or gold-standard ratings saved for scales
used in training.

------------------------------------------------------------------------

## 4 Part 2: Category Development (“1. Development”)

Before using a new coding scheme for coder training or large-scale live
coding, you should test whether multiple raters apply the category
definitions consistently. The **1. Development** workspace is designed
specifically for this phase: it requires **neither prior codings nor
pre-existing gold standards**.

### 4.1 Purpose and Workflow (SQLite vs. MySQL/MariaDB)

In **1. Development**, teams create structured **reliability sessions**
where multiple coders independently rate the exact same sample of case
texts on a chosen scale:

- **Local Mode (SQLite):** Coders sign in **sequentially** on the same
  computer using their own accounts and rate the same session one after
  another.
- **Server Mode (MySQL/MariaDB):** Multiple coders can work **in
  parallel** through their web browsers on the exact same session at the
  same time.
- **Permissions:** Every signed-in user can create new reliability
  sessions and participate in open sessions. Administrators can
  additionally manage, close, or delete any session across the project
  and promote unanimous cases to gold standards.

### 4.2 Creating a Reliability Session

1.  Open the **1. Development** tab in the top navigation bar (directly
    to the right of **Dashboard**).
2.  Click **Create New Session** and configure:
    - **Session Title:** A clear name for the calibration round (for
      example `CogAct – Pilot Round 1`).
    - **Coding Dimension / Scale:** The scale whose quality you want to
      evaluate.
    - **Text Selection / Source:** Draw texts randomly from **all
      permitted text sources** or from one specific **text source**.
    - **Number of Case Texts ($`N`$):** Choose how many case texts to
      include in the session. A live counter shows how many texts are
      available in the chosen pool.
3.  Save the session. The drawn text list is permanently locked to the
    session so that **every participating coder always evaluates the
    exact same set of texts**.

### 4.3 Blind Coding, Session Overview, and Stored Reliability Metrics

Every session stays listed in the **Session Overview** under **1.
Development** with its current status (`Open` or `Closed`), number of
participating coders, and stored reliability metrics so it can be
reopened at any time:

1.  **Independent blind coding:** Click **Code** or **Open Details** on
    an open session. While rating the session texts, other coders’
    scores remain completely hidden (**blind coding**). Session ratings
    are stored separately from field codings.
2.  **Strict rule for fewer than two coders:** As long as only **one**
    user has submitted ratings in a session, **no reliability values are
    displayed** (a clear notice is shown instead).
3.  **Automatic multi-rater and pairwise metrics with two or more
    coders:** As soon as **at least two coders** have rated texts in the
    session, the app automatically computes and persists both
    **multi-rater metrics** (such as Krippendorff’s alpha, Fleiss’
    kappa, mean pairwise agreement, and weighted ordinal measures) and a
    **pairwise comparison table** for every coder pair.
4.  **Full-text CSV export:** Once blind coding is completed (or with
    administrator access), download the complete session rating
    matrix—including full case texts and source metadata—as well as the
    stored reliability metrics as CSV files.

### 4.4 Promoting Unanimous Cases to Gold Standards (Administrators Only)

When a reliability session produces unanimous ratings for individual
texts, administrators can promote those cases directly into the
reference pool for **2. Training**:

1.  Sign in as an **administrator** and open the detail view of a
    session in **1. Development**.
2.  Click **Promote Unanimous Cases to Gold Standard**.
3.  The app automatically identifies all session texts with **100%
    agreement from at least 2 coders per text** and opens a **preview
    and confirmation dialog**.
4.  Review the candidate table (Text ID, text excerpt, unanimous score,
    number of coders). If a gold standard already exists in
    `user_ratings` for a text and scale, the dialog flags it as a
    conflict and lets you choose between:
    - **Skip existing gold standards** (insert only new cases), or
    - **Overwrite existing gold standards** (update existing reference
      scores).
5.  Confirm promotion. Promoted cases are stored under the canonical
    `gold_standard` system account while keeping the original session
    ratings untouched as an immutable audit trail. The promoted cases
    are immediately available in **2. Training**.

### 4.5 Part 2 Checklist — Ready for Coder Training?

At least one reliability session created in **1. Development** (scale,
source pool, and sample size $`N`$ selected).

The same session rated independently (blindly) by at least two coders.

Multi-rater metrics and pairwise coder comparisons reviewed (if
agreement is low, refine anchor descriptions in **Admin Console -\>
Scales Management** and run a new session).

Unanimous cases (100% agreement, at least 2 coders) promoted as gold
standards for **2. Training**.

------------------------------------------------------------------------

## 5 Part 3: The Coding Process

Your project setup and category development are now complete. Next, add
your coders, let them practice in **2. Training**, and start live coding
in **3. Coding**.

### 5.1 Step 1: Add New Users and Grant Permissions (`User Management`)

CodingManageR has two user roles:

- **Coder (`user`)**: Sees **Dashboard**, **1. Development**, **2.
  Training**, and **3. Coding**. In **3. Coding** (and when selecting
  sources in **1. Development**), coders only see the scales, text
  sources, and coding sources that an admin unlocks for them.
- **Administrator (`admin`)**: Has access to all scales, all sources,
  all sessions in **1. Development**, and the full **Admin Console**.

Follow these steps to add a new coder:

1.  Open **Admin Console -\> User Management** (see Figure 5) and click
    **Add User**.
2.  Enter a unique **Username**, choose role **`user`**, and keep the
    account **Active**. Type an **Access Token** or click the generator
    button to create a cryptographically random password, and **write it
    down immediately before saving** (it is shown only once in the
    form).
3.  Save the user. CodingManageR hashes the password immediately via
    `sodium` (Argon2id) and masks all credentials in the user table.
    Share the username and access token with the coder safely.
4.  Find the new coder in the table. Click the **Scales** and
    **Sources** permission buttons to unlock:
    - Which **Coding Scales** they can rate in **3. Coding** (and select
      for new sessions in **1. Development**).
    - Which **Text Sources** (text pools) they can read.
    - Which **Coding Sources** (protocols) their ratings are saved
      under.

> **Important — No password recovery:** Because all passwords are stored
> irreversibly encrypted via `sodium`, neither coders nor administrators
> can retrieve a forgotten password. If a coder forgets their password,
> an administrator can assign a new one via **Edit** (leave the password
> field blank to keep the current password unchanged). Administrators
> must record their own credentials carefully, as lost admin passwords
> cannot be recovered automatically.

> **Need to pause a coder later?** Set their status to **Inactive** in
> **User Management**. They cannot sign in anymore, but all of their
> saved ratings stay safe.

![Admin Console User Management subtab listing user accounts, roles,
masked encrypted credentials, active toggles, and scale and source
permission buttons.](figures/05-admin-users.png)

Figure 5: Admin Console — User Management showing user roles, masked
encrypted passwords, active status toggles, and scale/source
permissions.

### 5.2 Step 2: Practice in `2. Training` and Review the Dashboard

Coders should practice in **2. Training** before they code real study
data. Any signed-in user can practice on any scale that has
already-coded reference ratings or gold standards promoted from **1.
Development**.

#### 5.2.1 Completing a Training Session

1.  Sign in and open the **2. Training** tab.
2.  Pick a **Coding Dimension / Scale** from the dropdown menu.
3.  Choose how many training cases you want to rate. The app draws a
    balanced set of already-coded reference cases for that category
    covering every level (`0` to `max_value`).
4.  Optional: Click **Show Criteria & Examples** to read example texts
    before you start.
5.  Click **Start Training**.
6.  Rate each case (see Figure 6):
    - Read the case text on the left side.
    - Move the rating slider on the right side to choose your score. The
      definition box updates live to explain the selected number.
    - Click **Save & Next Case**. On the last text, click **Finish
      Training & View Results**. To stop early without saving a finished
      run, click **Abort Training**.
7.  At the end, the app compares your scores with the stored reference
    codings across all selected cases. You see your inter-rater
    reliability scores and a case-by-case table. You can click
    **Download Training Results (.csv)** to save a copy, or click
    **Start New Training** to try again.

![2. Training workspace displaying a case text on the left and the
ordinal rating slider with a live level definition box on the
right.](figures/03-coding-training.png)

Figure 6: 2. Training workspace displaying the current reference case
text alongside the rating slider and live level anchor definition.

#### 5.2.2 Checking Personal Progress on the `Dashboard`

Open the **Dashboard** tab at any time to check your progress (see
Figure 7):

- **Learning & Coding Progress** subtab:
  - Top cards show your total **Live Codings**, **Training Ratings**,
    and **Training Sessions**.
  - The chart shows how your agreement improves over time. You can view
    four main metrics together or pick any of the 16 single metrics.
  - Tables below list every finished training run and show how many open
    cases remain per scale.
- **Scales Overview & Requirements** subtab:
  - Shows a searchable codebook of all scales unlocked for you, with
    every score range and anchor example.

> **Tip:** Click **Refresh View** in the top bar if an admin adds new
> scales, texts, or permissions while you are signed in.

![Personal Dashboard displaying KPI cards for live codings, training
ratings, and sessions alongside the longitudinal reliability trend
chart.](figures/02-dashboard.png)

Figure 7: Personal Dashboard showing coding KPI cards, longitudinal
reliability trajectories across training sessions, and per-scale
progress tables.

### 5.3 Step 3: Record Real Ratings in `3. Coding`

When a coder finishes training and has permissions unlocked, they can
start real data coding.

#### 5.3.1 Configuring the Workspace

1.  Open the **3. Coding** tab.
2.  Choose three settings:
    - **Coding Dimension / Scale:** Pick one of your unlocked scales.
    - **Case Selection Mode (Text Pool):** Draw random open cases from
      all your unlocked text sources, or pick one specific text source.
    - **Coding Source / Protocol:** Pick the coding source under which
      your ratings will be saved.
3.  Check the live counter to see how many open cases remain. Then click
    **Start Coding / Load Case**.

#### 5.3.2 Rating Cases

1.  Read the case text on the left (see Figure 8). Check the scale and
    source details in the banner at the top.
2.  Choose your score with the slider on the right. Read the live level
    definition box, or click **Show Criteria & Examples** when a case is
    hard to judge.
3.  Click **Save & Next Case**. The app saves your rating and loads the
    next open text right away.
4.  Need to change scales or take a break? Click **Back to
    Configuration** at any time.

The app skips already-coded texts and gold-standard training cases
automatically. When no open cases remain in a pool, the app tells you so
you can pick another scale or text source.

![3. Coding workspace showing the active scale and source banner, case
text panel on the left, rating slider with live stage guidance on the
right, and Save and Next Case button.](figures/04-live-coding.png)

Figure 8: 3. Coding workspace displaying the active scale and source
banner, case text panel, rating slider with live stage guidance, and
Save & Next Case controls.

### 5.4 Part 3 Checklist — Smooth Daily Coding

Coder account created with an access token in **User Management**.

Needed **Scales**, **Text Sources**, and **Coding Sources** unlocked for
the coder.

Coder finished at least one session in **2. Training** and checked the
**Dashboard**.

Coder selects scale, text pool, and coding source in **3. Coding** and
saves ratings with **Save & Next Case**.

------------------------------------------------------------------------

## 6 Part 4: Further Options for Administrators

The **Admin Console** also includes five tools for quality checks, data
fixes, exports, bulk uploads, and database maintenance.

### 6.1 Monitor Team Quality (`Reliability & Progress`)

Open the **Reliability & Progress** subtab to check activity and
agreement across your whole team (see Figure 9):

- View project totals for live codings, finished training sessions, and
  team averages.
- Filter by **coder**, **scale**, and **reliability metric**. Compare
  coders in a bar chart and a summary table.
- Click a coder’s detail button in the table to open a pop-up window. It
  shows all of their training sessions and live codings. This helps you
  spot scales where the team needs clearer examples or more discussion.

![Admin Console Reliability and Progress subtab displaying team KPI
summary cards, filter controls, a coder comparison bar chart, and a
summary table.](figures/09-admin-reliability.png)

Figure 9: Admin Console — Reliability & Progress comparing team training
performance and inter-rater reliability metrics across coders.

### 6.2 Find and Correct Stored Ratings (`Edit Codings`)

Mistakes happen. Sometimes a coder clicks the wrong number before
saving.

1.  Open the **Edit Codings** subtab (see Figure 10).
2.  Filter saved ratings by **rating type** (`kodierung`,
    `gold_standard`, or `schulung`), **scale**, **coder**, **case ID**,
    or a keyword from the text.
3.  Click the edit button on the row you want to fix and enter the new
    score. The app makes sure the new score stays inside the scale’s
    `0..max_value` range.

![Admin Console Edit Codings subtab with rating type, scale, and keyword
filters above a searchable table of stored ratings with edit
buttons.](figures/10-admin-edit-codings.png)

Figure 10: Admin Console — Edit Codings for filtering stored ratings by
type, scale, coder, or keyword and correcting individual score values.

### 6.3 Export Research Datasets and Backups (`Data & Import/Export`)

Use this subtab when you want to analyze your data in R, SPSS, Excel, or
Python, or make a backup (see Figure 11):

- **Consolidated Master Dataset Export:** Combines ratings, full case
  texts, scale definitions, and full source citations in one
  ready-to-use CSV file. You can filter by **Scales**, **Sources**, or
  **Users** before you download.
- **Raw Table Backups:** Download single CSV files for each main table
  (`scale_definitions`, `texts`, `sources`, `user_ratings`, and
  `coding_training`) for clean archiving.
- **Full Local Project Snapshot (SQLite Mode):** In Local Mode, you can
  also back up the whole project in one step. Stop the app cleanly first
  (so SQLite closes its Write-Ahead Log files), then copy your `.sqlite`
  file.

### 6.4 Bulk CSV Uploads with Built-In Validation (`Data & Import/Export`)

You can upload or update five tables at once: **Scales**, **Case
Texts**, **Sources Directory**, **Ratings & Gold Standard**, and
**Training Sessions**.

Follow these steps so your upload works on the first try:

1.  Click **Download CSV Template** next to the upload field. This
    guarantees that all column names match.
2.  When uploading **Case Texts (`texts`)** or **Ratings
    (`user_ratings`)**, verify that every `source_id` matches an
    existing numeric **`ID`** listed in the first column of **Admin
    Console -\> Sources Directory** (see Section 3.4.1).
3.  Save your table as a **UTF-8 CSV** file (keeps special characters
    safe) with a **semicolon (`;`)** between columns, not a comma.
4.  Upload your file. The app cleans small formatting issues and checks
    every column and foreign key before changing the database.
5.  In the confirmation window, choose **append** (add new rows) or
    **replace** (replace the whole table). If an append upload contains
    IDs that already exist, the app warns you. You can choose to skip
    those rows or update them with the new CSV values. Every import runs
    inside a protected **database transaction**: if any error happens,
    the app cancels the upload and leaves your old data untouched.

![Admin Console Data and Import/Export subtab showing consolidated
master dataset export filters, raw table backups, and CSV upload
controls.](figures/11-admin-data-import-export.png)

Figure 11: Admin Console — Data & Import/Export for filtered
consolidated master dataset exports, raw table backups, and
schema-validated bulk CSV uploads.

### 6.5 Check Database Health and Integrity (`DB Diagnosis`)

Open **DB Diagnosis** after big CSV uploads or from time to time during
a long study (see Figure 12):

- **Table Overview:** Shows live row counts and status for all 14
  database tables—the 9 core tables (`user_tokens`, `sources`, `texts`,
  `scale_definitions`, `user_ratings`, `coding_training`, and the three
  permission tables) plus the 5 Development session tables
  (`reliability_sessions`, `reliability_session_items`,
  `reliability_session_ratings`, `reliability_session_metrics`, and
  `reliability_session_pairwise`).
- **Integrity Audit:** Checks for broken links, such as a rating
  pointing to a missing text or scale, or a text without a valid source.
  It also checks that foreign-key protection (rules that keep linked
  tables consistent) is active.

![Admin Console DB Diagnosis subtab displaying live row counts for the
database tables and relational integrity audit status
cards.](figures/12-admin-db-diagnosis.png)

Figure 12: Admin Console — DB Diagnosis summarizing live row counts
across the database tables and relational integrity checks.

### 6.6 Administrator Quick-Reference Table

| What do you want to do? | Open this area / subtab |
|:---|:---|
| Validate new categories without gold standards & promote unanimous cases | **1. Development** |
| Add a coder, reset a password, or unlock scales and sources | **Admin Console -\> User Management** |
| Link case texts to their sources | **Admin Console -\> Case Texts & Source Assignment** |
| Add or edit citations, licenses, and coding protocols | **Admin Console -\> Sources Directory** |
| Create a new scale or edit anchor examples | **Admin Console -\> Scales Management** |
| Compare coder agreement across training runs | **Admin Console -\> Reliability & Progress** |
| Find and fix a single rating value | **Admin Console -\> Edit Codings** |
| Export analysis-ready CSV data or upload CSV tables | **Admin Console -\> Data & Import/Export** |
| Check table row counts and database health | **Admin Console -\> DB Diagnosis** |
