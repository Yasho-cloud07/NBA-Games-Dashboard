# Sports Engagement Dashboard

A MySQL database for NBA games and play-by-play data, with the results published as a Tableau Public dashboard.

**Live dashboard:** https://public.tableau.com/views/SportsEngagement/SportsEngagement

Course project for Advanced Database Systems, Fall 2025, built by a team of two.

## My contributions

- **ETL:** built staging views (`stg_teams`, `stg_players`, `stg_games`, `stg_pbp`) that clean raw data before loading
- **Transformation:** standardized team codes, cleaned clock formats and computed score differences during load
- **Update and delete operations:** edited player details and play notes, and removed demo records without breaking referential integrity
- **Analytics:** wrote queries such as ranking teams by scoring events
- **Delivery:** reverse-engineered the EER diagram, packaged scripts and helped document setup

## The database

| Table | Holds |
|---|---|
| `league` | Leagues |
| `team` | Teams, unique by code within a league |
| `player` | Players, with an optional team |
| `game` | Season, date, venue, home and away teams |
| `play` | Ordered play-by-play events and scores |

- Foreign keys connect the tables, and deleting a game also deletes its plays
- Indexes on game date and play joins speed up analysis
- Upserts let the load run again without creating duplicates

## Tools

MySQL 8.0 (InnoDB), MySQL Workbench, SQL, Tableau Public

## Running it

The database runs locally and is not hosted online. You need MySQL 8.0 or later, because earlier versions do not enforce `CHECK` constraints. Create the tables first, then the staging views, then load the data and run the queries.

## Possible next steps

A user interface for editing records, cloud hosting, player efficiency metrics and role-based access.
