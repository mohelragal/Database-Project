# STRIDE | Python, Flask and MySQL

This is the Python edition. Use the files in this folder together. No Node.js, SQLite or separate web server is needed. The store uses a local MySQL 8.0.29+ server with InnoDB. It was tested with MySQL 8.0.46 and Python 3.14.

## Updating the earlier Python store

Stop the old server with Ctrl+C, then run python website/app.py from this folder. On the first successful MySQL login, photos.py upgrades the eight original sample products to Nike, adidas and PUMA models. The first run needs permission to create receipt_names. Only the original ID and name pairs are changed. Stock and prices stay in place, so carts and pending supplier orders now refer to the new models. Past orders retain their original product names. The separate Upgrade_Models.sql file is for Workbench users upgrading the prior 16-product edition. If you use a limited MySQL account, run the new Stride_Setup.sql once as the database administrator. A new installation should start with Part 1 below.

Use the Nike, adidas or PUMA filters or search for a style code such as B75806. Each new model has EU 39–44 demo inventory and an editable sample EGP price. The website serves the included photos locally. PHOTO_SOURCES.md lists the product pages and image credits.

### Remove or restore a product

On the 16-model edition, restart the Python server once with an account allowed to add the products.archived_at column. Alternatively, run Upgrade_Inventory.sql in Workbench. Eight more styles are installed once. Prices are classroom examples in EGP.

As an admin, open Inventory and click Remove beside the product. Confirm to hide every size from the shop and active inventory. At the top of Inventory, expand Removed products and click Restore to reverse it. Past orders, images and stock are retained. Pending deliveries can still be confirmed. An unavailable cart item must be removed before payment.

### Add your own photo

1. Sign in as admin@stride.test with Stride2026 and open Inventory.
2. Open a product or choose Add a product. Select a JPG, PNG or WebP file up to 5 MB under Photo.
3. Fill in the product fields and choose Save or Add product. For an existing product, leaving Photo empty keeps its picture. User uploads receive random filenames.
4. Return to Shop. Your image is also visible in the cart. When moving the store, back up both MySQL and website/static/photos.

## Part 1. Create the database once

1. Right-click Stride-Inventory.zip and choose Extract All. Open project-stride-python.
2. Open MySQL Workbench. Double-click your local connection. Write down your connection username and port, usually root and 3306. Use your own MySQL password. It is unrelated to the store passwords below.
3. Choose File > Open SQL Script or press Ctrl+Shift+O. Choose **Stride_Setup.sql** from the newly extracted folder.
4. Press Ctrl+Home to clear any selection. Press **Ctrl+Shift+Enter** to execute the entire script. The first lightning bolt also runs the whole file when no text is selected. Avoid executing just the statement under the cursor.
5. Check the result grids. The first shows stride_store, 24 products, 144 size records, 3 orders and 5015.00 EGP. The second lists the products. Refresh the SCHEMAS panel and expand stride_store > Tables.
6. The setup script already contains database_DDL.sql and database_DML.sql. You only need Stride_Setup.sql. Rerunning it skips seeding a populated store. Existing user changes are retained. It does not import data from SQLite.

## Part 2. Start the Python site

1. Leave MySQL Server running. In the extracted folder, double-click **Start.cmd**. Keep its window open. The launcher checks for Python 3.14 in your user folder, then tries py and python. If necessary, install Python 3.12 or newer from https://www.python.org/downloads/ with the launcher or PATH option.
2. The launcher uses installed Flask and PyMySQL if available. Missing dependencies are installed in the project's .venv folder. The first installation needs internet. If MySQL requires RSA support, the launcher installs it locally and asks you to sign in again.
3. At the username prompt press Enter for root or enter your own MySQL username. At the port prompt press Enter for 3306 or enter your local MySQL port.
4. Enter your MySQL password and press Enter. Nothing appears while typing. Never send this password in chat or store it in GitHub.
5. The browser opens automatically. If needed, visit http://127.0.0.1:5000 and click Account.
6. Sign in using the demo accounts below. Use Sign out to switch accounts. Stop the site with Ctrl+C in the terminal. Next time, start at Part 2. Stored records survive restarts.

| Role | Email | Password |
| --- | --- | --- |
| Customer with a cart | omar@stride.test | Stride2026 |
| Customer | mona@stride.test | Stride2026 |
| Admin | admin@stride.test | Stride2026 |

The following walkthrough assumes the starting data on a fresh installation.

## Part 3. Verify that Python and Workbench share data

1. Sign in as Omar. Cart contains one PUMA Speedcat OG in EU 42 for EGP 1,450.
2. Enter STRIDE10, choose Decline test payment and click Pay now. Return to Cart. The item remains. The inactive code SPRING also rejects checkout.
3. Enter STRIDE10 again, approve the test payment and click Pay now. The new receipt shows EGP 1,305. The quantity of EU 42 falls from nine to eight.
4. Open a new Workbench query tab and execute these statements together. Look at the most recent receipt, since rolled-back transactions can leave gaps in MySQL IDs.

```sql
USE stride_store;
SELECT id, paid, code, net / 100 AS paid_egp FROM totals ORDER BY id DESC;
SELECT p.title, v.size, v.stock FROM products p JOIN variants v ON v.product=p.id
WHERE p.title='PUMA Speedcat OG' AND v.size=42;
```

5. Sign out and enter as admin. Confirm the adidas Campus 00s delivery under Inventory. EU 42 increases from zero to ten. Open Nike Air Max 90, choose EU 42 and reorder five pairs. Check Reports for the pending order.
6. Test adding a product and another size. Update the STRIDE10 discount under Promos. Old receipt totals remain the same.

## Manual alternative

Open Command Prompt in project-stride-python. On this PC you can use the following commands if the py launcher does not detect Python.

```bat
"%LOCALAPPDATA%\Python\pythoncore-3.14-64\python.exe" -m venv .venv
.venv\Scripts\python.exe -m pip install -r requirements.txt
.venv\Scripts\python.exe website\app.py
```

On another PC, replace the quoted Python path with py -3 or python. If port 5000 is occupied, run `set STRIDE_PORT=5100` in Command Prompt before running the app in that window.

## Troubleshooting

- Error 1046 means no default database. Execute Stride_Setup.sql from the beginning, including CREATE DATABASE and USE.
- Error 1064 near PRAGMA means the earlier SQLite file was opened. Close that tab and open the Python edition's Stride_Setup.sql.
- Error 1045 means MySQL rejected the credentials. Use the local Workbench login. Error 1049 means the database is missing. Error 2003 means the server is unreachable. Verify MySQL Server is running and the port matches Workbench.
- Creating the schema needs database, trigger, view and routine privileges. Use your local administrator account for setup. The site only needs SELECT, INSERT, UPDATE and DELETE on stride_store. For a dedicated local account, grant only those permissions.
- On a shared server, use an administrator-approved separate schema. This classroom demo assumes a local server and a fresh stride_store schema.
- Flask's development server warning is expected. Keep this demo on your computer. Payments are simulated, accounts are fictional and pickup is assumed.

## Study map

Read report.pdf and open STUDY.html in your browser for the explanations and practice. In website/app.py follow the Flask routes. In website/db.py see parameterized SQL, checkout and five reports. The templates folder holds HTML and the static folder contains CSS. The database has eleven tables, six triggers, one view and a seed procedure. The PDF's last page has fields for your group ID, names and real contributions. Rename the project folder with your group ID before uploading to your own repository.

