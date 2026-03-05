# Instacart Data Warehouse & Reorder Prediction

**Tác giả:** Bondy (Sinh viên ngành Hệ thống Thông tin - Trường Đại học Công nghệ Thông tin, ĐHQG-HCM)

## 📌 Tổng quan dự án (Project Overview)
Dự án này xây dựng một hệ thống Data Warehouse hoàn chỉnh áp dụng kiến trúc **Medallion (Bronze - Silver - Gold)** trên SQL Server, kết hợp với xây dựng mô hình Machine Learning bằng **PySpark** để dự đoán khả năng mua lại sản phẩm (Reorder) của khách hàng. Nguồn dữ liệu sử dụng là bộ dữ liệu Instacart Online Grocery Basket Analysis.

## 🏛️ Kiến trúc dữ liệu (Data Architecture)
Hệ thống tuân thủ chặt chẽ kiến trúc Medallion với quy trình luân chuyển và làm sạch dữ liệu tự động, lưu trữ lịch sử xử lý thông qua bảng `load_audit`.

![Data Architecture](img\Medallion.png)

### 1. Nguồn dữ liệu (Source)
Bộ dữ liệu gốc bao gồm các file CSV: `aisles`, `departments`, `products`, `orders`, `order_products__prior`, và `order_products__train`.

### 2. Các tầng dữ liệu (Medallion Layers)
* **🥉 Bronze Layer:** * Tiếp nhận dữ liệu thô (Raw Data) trực tiếp từ file CSV thông qua lệnh `BULK INSERT`.
    * Tốc độ tải nhanh, giữ nguyên định dạng ban đầu.
* **🥈 Silver Layer:** * Làm sạch và chuẩn hóa dữ liệu: Xử lý chuỗi (Trim, Lowercase), xử lý giá trị NULL, loại bỏ dữ liệu ngoại lệ (các đơn hàng có tham số thời gian không hợp lệ).
    * Khử trùng lặp (Deduplication) sử dụng `ROW_NUMBER()`.
    * Hợp nhất dữ liệu chi tiết đơn hàng (`order_products__prior` và `order_products__train` thành `order_products`).
    * Thiết lập Primary Keys và Indexes để tối ưu hiệu suất truy vấn.
* **🥇 Gold Layer:** * Mô hình hóa dữ liệu (Dimensional Modeling) theo mô hình Schema (Star Schema).
    * Xây dựng các bảng Dimensions (`dim_customer`, `dim_products`) và Fact Table (`fact_orders`).
    * Chuẩn bị sẵn bảng `gold.predictions` để lưu trữ kết quả dự đoán từ mô hình Machine Learning.

## 🗄️ Sơ đồ thực thể kết nối (ERD)
Dưới đây là sơ đồ thể hiện mối quan hệ giữa các bảng dữ liệu trong hệ thống phân phối bán lẻ:

![Entity-Relationship Diagram](img\ERD.png)

## 🤖 Machine Learning (Dự đoán Reorder)
Phân tích dữ liệu và huấn luyện mô hình được thực hiện bằng **PySpark** (`run.py`).

* **Kết nối dữ liệu:** Đọc dữ liệu trực tiếp từ bảng `gold.fact_orders` trên SQL Server qua giao thức JDBC.
* **Feature Engineering:** Tổng hợp các đặc trưng quan trọng như `order_number`, `order_dow`, `order_hour_of_day`, `days_since_prior_order`, `add_to_cart_order`, và tính toán trung bình khả năng được mua lại của sản phẩm (`avg_reordered`).
* **Mô hình sử dụng:** Thuật toán **Random Forest Classifier** kết hợp cùng `VectorAssembler`.
* **Tối ưu tham số (Hyperparameter Tuning):** Sử dụng `CrossValidator` (3 folds) với `ParamGridBuilder` để tìm ra số lượng cây (numTrees) và độ sâu (maxDepth) tối ưu nhất.

### Đánh giá mô hình (Model Evaluation)
Mô hình đạt được hiệu suất phân loại khá tốt với các chỉ số chi tiết như sau:

![Model Evaluation Metrics](img\Metrics.png)

**Confusion Matrix (Ma trận nhầm lẫn):**
* **True Positives (TP):** 3,426,448
* **True Negatives (TN):** 1,605,403
* **False Positives (FP):** 1,168,872
* **False Negatives (FN):** 566,279

**Metrics (Chỉ số đánh giá):**
* **Accuracy:** 74.36%
* **Precision:** 0.7456
* **Recall:** 0.8582
* **F1-Score:** 0.7980
* **ROC-AUC:** 0.8055

## 🚀 Hướng dẫn chạy dự án (How to Run)

**1. Khởi tạo Cơ sở dữ liệu:**
   * Mở SQL Server Management Studio (SSMS).
   * Chạy file `Bronze/CreateDB.sql` để khởi tạo DB `DataWareHouse` và các bảng Bronze.
   * Cập nhật đường dẫn file CSV trong thủ tục `bronze.addData` ở file `Bronze/InsertData.sql` và thực thi kịch bản để tải dữ liệu thô.

**2. Chuẩn hóa & Nâng cấp dữ liệu (Silver & Gold):**
   * Lần lượt chạy các file `Silver/CreateDB.sql`, `Silver/CleanDB.sql`, và `Silver/index.sql` để làm sạch dữ liệu và tạo bảng Silver.
   * Chạy `Gold/View.sql` để mô hình hóa và load dữ liệu vào các bảng Fact & Dim.

**3. Chạy PySpark Model:**
   * Cài đặt thư viện: `pip install pyspark`
   * Cấu hình Hadoop và tải Driver JDBC của SQL Server tương ứng (`mssql-jdbc`).
   * Cập nhật các biến môi trường (`JDBC_JAR`, `AUTH_DLL`, thông tin `SERVER`) trong file `run.py`.
   * Thực thi mã: `python run.py`