create database fpi_db;
use fpi_db;

create table fpi(
date Date,
admin1 varchar(50),
admin2 varchar(50),
market varchar(50),
market_id int,
latitude float,
longitude float,
category varchar(50),
commodity varchar(50),
commodity_id int,
unit varchar(20),
priceflag varchar(20),
pricetype varchar(20),
currency varchar(10),
price float,
usdprice float);

#Checking to see if there are null values
select 
  sum(case when date is null then 1 else 0 end) as null_date,
  sum(case when admin1 is null then 1 else 0 end) as null_admin1,
  sum(case when admin2 is null then 1 else 0 end) as null_admin2,
  sum(case when market is null then 1 else 0 end) as null_market,
  sum(case when market_id is null then 1 else 0 end) as null_market_id,
  sum(case when latitude is null then 1 else 0 end) as null_latitude,
  sum(case when longitude is null then 1 else 0 end) as null_longitude,
  sum(case when category is null then 1 else 0 end) as null_category,
  sum(case when commodity is null then 1 else 0 end) as null_commodity,
  sum(case when commodity_id is null then 1 else 0 end) as null_commodity_id,
  sum(case when unit is null then 1 else 0 end) as null_unit,
  sum(case when priceflag is null then 1 else 0 end) as null_priceflag,
  sum(case when pricetype is null then 1 else 0 end) as null_pricetype,
  sum(case when currency is null then 1 else 0 end) as null_currency,
  sum(case when price is null then 1 else 0 end) as null_price,
  sum(case when usdprice is null then 1 else 0 end) as null_usdprice
from fpi;

# Checking for duplicates
select date,admin1,admin2,market,market_id,latitude,longitude,category,commodity,commodity_id,unit,priceflag,pricetype,currency,price,usdprice,
count(*) as duplicate_count
from fpi
group by 
  date, admin1, admin2, market, market_id, latitude, longitude, 
  category, commodity, commodity_id, unit, priceflag, pricetype, 
  currency, price, usdprice
having count(*) > 1;

#Q1: Number of records:
select count(*) as total_records from fpi;

#Q2: How many unique commodities and markets are present in the data?
select count(distinct commodity) as unique_commodity, count(distinct market) as unique_market from fpi;

#Q3: What are the different commodities?
select distinct commodity from fpi order by commodity;

#Q4: What is the time span covered by the data?
select min(date) as earliest_date, max(date) as latest_date from fpi;

#Q5: Which region has the most records?
select admin1, count(*) as total_records from fpi group by admin1 order by total_records desc;

#Q6: Number of markets per state
select admin1, count(distinct market) as markets from fpi group by admin1
order by markets desc;

#Q7: Which district has the highest entries recorded?
select admin2, count(*) as total_records from fpi group by admin2 order by total_records desc;

#Q8: What are the different units in the data
select distinct unit from fpi order by unit;

#Q9: how many commodities are there per category?
select category, count(distinct commodity) as commodities
from fpi
group by category
order by commodities desc;


#Q10: Commodities average pricing
select 
  commodity,
  unit,
  count(*) as num_records,
  round(avg(price), 2) as avg_price
from fpi
group by commodity, unit
order by avg_price desc;

#this is not the best way to find the average price as all the commodities are in a different unit.

#To get a more fair understanding of the pricing, lets normalize the units

#10: Average price per KG for the commodities
 select commodity,unit,
  count(*) as num_records,
  round(avg(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      else null
    end
  ), 2) as avg_price_per_kg
from fpi
where unit in ('100KG', 'KG')
group by commodity, unit
order by avg_price_per_kg desc;

# Q11: Average price per L
select commodity,unit,
  count(*) as num_records,
  round(avg(price), 2) as avg_price_per_liter
from fpi
where upper(unit) = 'L'
group by commodity, unit
order by avg_price_per_liter desc;

# Q12: Which commodity has the highest average price in which region?
with normalized_prices as (select admin1,commodity,
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      else null
    end as price_per_kg
  from fpi
  where upper(unit) in ('100KG', 'KG')
),
avg_prices as (select admin1,commodity, round(avg(price_per_kg), 2) as avg_price_per_kg
  from normalized_prices
  group by admin1, commodity
),
ranked as (select admin1,commodity,avg_price_per_kg,row_number() over (partition by admin1 order by avg_price_per_kg desc) as rn
  from avg_prices
)
select admin1 as region,commodity,avg_price_per_kg from ranked where rn = 1 order by region;

#Lets see how time has impacted the price of commodities:

#Q 13: How has the price of the commodities been over the years?
select category, year(date) as year,
  round(avg(
    case 
      when upper(unit)='100KG' then price / 100
      when upper(unit)='KG' then price
      when upper(unit)='L' then price * 0.9
      else null
    end
  ), 2) as avg_price_per_unit,
  count(*) as num_records
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by category, year
order by category, year;

#Q14: inflation tracking
with yearly_avg as (select commodity,year(date) as year,round(avg(
      case 
        when upper(unit) = '100KG' then price / 100
        when upper(unit) = 'KG' then price
        when upper(unit) = 'L' then price * 0.9
        else null
      end
    ), 2) as avg_price
  from fpi
  where upper(unit) in ('100KG', 'KG', 'L')
  group by commodity, year(date)
),
inflation as (select y1.commodity,y1.year as year,
    y1.avg_price as current_year_price,
    y0.avg_price as previous_year_price,
    round(((y1.avg_price - y0.avg_price) / y0.avg_price) * 100, 2) as inflation_rate_percent
from yearly_avg y1 
join yearly_avg y0 on y1.commodity = y0.commodity and y1.year = y0.year + 1
)
select * from inflation
order by commodity, year;

#Q 15: price voltality
select 
  commodity, 
  round(stddev(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      when upper(unit) = 'L' then price * 0.9
      else null
    end
  ), 2) as price_volatility
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by commodity
order by price_volatility desc;

#Q 16: What the highest price recorded per commodity?
select 
  commodity, 
  max(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      when upper(unit) = 'L' then price * 0.9
      else null
    end
  ) as max_price_per_kg
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by commodity
order by max_price_per_kg desc;

#Q17: Lowest price recorded:
select 
  commodity, 
  min(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      when upper(unit) = 'L' then price * 0.9
      else null
    end
  ) as min_price_per_kg
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by commodity
order by min_price_per_kg;

#Q18: Top 3 markets per commodity
select *
from (
  select commodity,market,
    round(avg(
      case 
        when upper(unit) = '100KG' then price / 100
        when upper(unit) = 'KG' then price
        when upper(unit) = 'L' then price * 0.9
        else null
      end
    ), 2) as avg_price_per_kg,
    row_number() over (partition by commodity order by avg(
      case 
        when upper(unit) = '100KG' then price / 100
        when upper(unit) = 'KG' then price
        when upper(unit) = 'L' then price * 0.9
        else null
      end
    ) desc) as rn
  from fpi
  where upper(unit) in ('100KG', 'KG', 'L')
  group by commodity, market
) ranked
where rn <= 3
order by commodity, rn;

#19: Markets with stable vs unstable prices?
select 
  market,
  round(stddev(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      when upper(unit) = 'L' then price * 0.9
      else null
    end
  ), 2) as price_volatility
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by market
order by price_volatility asc;

#Q20: Food categories ranked on price
select 
  category,
  round(avg(
    case 
      when upper(unit) = '100KG' then price / 100
      when upper(unit) = 'KG' then price
      when upper(unit) = 'L' then price * 0.9
      else null
    end
  ), 2) as avg_price_per_kg
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by category
order by avg_price_per_kg desc
limit 3;

#21 Which are the cheaper commodities in which region?
select admin1 as region, commodity,
  round(avg(
    case 
      when upper(unit)='100KG' then price / 100
      when upper(unit)='KG' then price
      when upper(unit)='L' then price * 0.9
    end
  ), 2) as avg_price_per_kg
from fpi
where upper(unit) in ('100KG', 'KG', 'L')
group by admin1, commodity
order by commodity, avg_price_per_kg;





















