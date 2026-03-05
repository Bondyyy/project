import pandas as pd
from faker import Faker
import random
import os
from datetime import datetime

def generate_instacart_data():
    fake = Faker()
    output_dir = 'D:\\Project\\fakeData'
    if not os.path.exists(output_dir):
        os.makedirs(output_dir)

    num_orders = random.randint(50, 100)
    
    orders_list = []
    order_products_train = []
    order_products_prior = []

    for _ in range(num_orders):
        order_id = fake.unique.random_int(min=1000000, max=9999999)
        user_id = random.randint(1, 1000)
        
        current_eval_set = "train" if random.random() < 0.8 else "prior"
        
        order_entry = {
            "order_id": order_id,
            "user_id": user_id,
            "eval_set": current_eval_set,
            "order_number": random.randint(1, 50),
            "order_dow": random.randint(0, 6),
            "order_hour_of_day": random.randint(0, 23),
            "days_since_prior_order": random.choice([None, random.randint(0, 30)])
        }
        orders_list.append(order_entry)

        num_items = random.randint(1, 12)
        for i in range(1, num_items + 1):
            product_entry = {
                "order_id": order_id,
                "product_id": random.randint(1, 50000),
                "add_to_cart_order": i, 
                "reordered": random.choice([0, 1])
            }
            
            if current_eval_set == "train":
                order_products_train.append(product_entry)
            else:
                order_products_prior.append(product_entry)

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    
    pd.DataFrame(orders_list).to_csv(f"{output_dir}/orders_{timestamp}.csv", index=False)
    pd.DataFrame(order_products_train).to_csv(f"{output_dir}/order_products__train_{timestamp}.csv", index=False)
    pd.DataFrame(order_products_prior).to_csv(f"{output_dir}/order_products__prior_{timestamp}.csv", index=False)
if __name__ == "__main__":
    generate_instacart_data()