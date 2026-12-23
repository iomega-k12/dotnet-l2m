# LegacyOrders – Source Code (Part 1: legacy .NET 6 app)

The **source code** participants write, in the order the lab guide uses. Everything else (project file, configuration, Docker, SQL seed script, React project files) is created by `Setup-LegacyOrders.ps1`.

**How to use this file:** for each entry, create the file at the path shown (relative to the `LegacyOrders` root folder) in VS Code, then paste the code block into it exactly.

Total source files: **67**

## Contents

| Step | Area | Files |
|---|---|---|
| A | Entities | F01–F05 |
| B | Data access: DbContext, configurations, seed data | F06–F11 |
| C | DTOs (request and response models) | F12–F22 |
| D | AutoMapper profile | F23 |
| E | FluentValidation validators | F24–F30 |
| F | Repositories and Unit of Work | F31–F40 |
| G | Exceptions and error-handling middleware | F41–F43 |
| H | Business services | F44–F51 |
| I | Controllers | F52–F54 |
| J | Startup and Program | F55–F56 |
| K | React client source | F57–F67 |

## Step A – Entities

### F01 · `src/LegacyOrders.Api/Models/Entities/OrderStatus.cs`

```csharp
namespace LegacyOrders.Api.Models.Entities
{
    public enum OrderStatus
    {
        Pending = 0,
        Confirmed = 1,
        Shipped = 2,
        Delivered = 3,
        Cancelled = 4
    }
}
```

### F02 · `src/LegacyOrders.Api/Models/Entities/Customer.cs`

```csharp
using System;
using System.Collections.Generic;

namespace LegacyOrders.Api.Models.Entities
{
    public class Customer
    {
        public Customer()
        {
            Orders = new List<Order>();
        }

        public int Id { get; set; }
        public string FirstName { get; set; }
        public string LastName { get; set; }
        public string Email { get; set; }
        public string Phone { get; set; }
        public string AddressLine1 { get; set; }
        public string City { get; set; }
        public string PostalCode { get; set; }
        public string Country { get; set; }
        public DateTime CreatedOn { get; set; }
        public DateTime? ModifiedOn { get; set; }

        public virtual ICollection<Order> Orders { get; set; }
    }
}
```

### F03 · `src/LegacyOrders.Api/Models/Entities/Product.cs`

```csharp
using System;

namespace LegacyOrders.Api.Models.Entities
{
    public class Product
    {
        public int Id { get; set; }
        public string Name { get; set; }
        public string Sku { get; set; }
        public string Description { get; set; }
        public string Category { get; set; }
        public decimal Price { get; set; }
        public int StockQuantity { get; set; }
        public bool IsActive { get; set; }
        public DateTime CreatedOn { get; set; }
        public DateTime? ModifiedOn { get; set; }
    }
}
```

### F04 · `src/LegacyOrders.Api/Models/Entities/Order.cs`

```csharp
using System;
using System.Collections.Generic;

namespace LegacyOrders.Api.Models.Entities
{
    public class Order
    {
        public Order()
        {
            Items = new List<OrderItem>();
        }

        public int Id { get; set; }
        public string OrderNumber { get; set; }
        public int CustomerId { get; set; }
        public DateTime OrderDate { get; set; }
        public OrderStatus Status { get; set; }
        public decimal TotalAmount { get; set; }
        public string Notes { get; set; }
        public DateTime? ModifiedOn { get; set; }

        public virtual Customer Customer { get; set; }
        public virtual ICollection<OrderItem> Items { get; set; }
    }
}
```

### F05 · `src/LegacyOrders.Api/Models/Entities/OrderItem.cs`

```csharp
namespace LegacyOrders.Api.Models.Entities
{
    public class OrderItem
    {
        public int Id { get; set; }
        public int OrderId { get; set; }
        public int ProductId { get; set; }
        public int Quantity { get; set; }
        public decimal UnitPrice { get; set; }
        public decimal LineTotal { get; set; }

        public virtual Order Order { get; set; }
        public virtual Product Product { get; set; }
    }
}
```

## Step B – Data access: DbContext, configurations, seed data

### F06 · `src/LegacyOrders.Api/Data/AppDbContext.cs`

```csharp
using LegacyOrders.Api.Models.Entities;
using Microsoft.EntityFrameworkCore;

namespace LegacyOrders.Api.Data
{
    public class AppDbContext : DbContext
    {
        public AppDbContext(DbContextOptions<AppDbContext> options)
            : base(options)
        {
        }

        public DbSet<Customer> Customers { get; set; }
        public DbSet<Product> Products { get; set; }
        public DbSet<Order> Orders { get; set; }
        public DbSet<OrderItem> OrderItems { get; set; }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);

            // Picks up every IEntityTypeConfiguration<T> in the Data/Configurations folder
            modelBuilder.ApplyConfigurationsFromAssembly(typeof(AppDbContext).Assembly);
        }
    }
}
```

### F07 · `src/LegacyOrders.Api/Data/Configurations/CustomerConfiguration.cs`

```csharp
using LegacyOrders.Api.Models.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace LegacyOrders.Api.Data.Configurations
{
    public class CustomerConfiguration : IEntityTypeConfiguration<Customer>
    {
        public void Configure(EntityTypeBuilder<Customer> builder)
        {
            builder.ToTable("Customers");
            builder.HasKey(c => c.Id);

            builder.Property(c => c.FirstName).IsRequired().HasMaxLength(100);
            builder.Property(c => c.LastName).IsRequired().HasMaxLength(100);
            builder.Property(c => c.Email).IsRequired().HasMaxLength(256);
            builder.Property(c => c.Phone).HasMaxLength(30);
            builder.Property(c => c.AddressLine1).HasMaxLength(200);
            builder.Property(c => c.City).HasMaxLength(100);
            builder.Property(c => c.PostalCode).HasMaxLength(20);
            builder.Property(c => c.Country).HasMaxLength(100);

            builder.HasIndex(c => c.Email).IsUnique();
        }
    }
}
```

### F08 · `src/LegacyOrders.Api/Data/Configurations/ProductConfiguration.cs`

```csharp
using LegacyOrders.Api.Models.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace LegacyOrders.Api.Data.Configurations
{
    public class ProductConfiguration : IEntityTypeConfiguration<Product>
    {
        public void Configure(EntityTypeBuilder<Product> builder)
        {
            builder.ToTable("Products");
            builder.HasKey(p => p.Id);

            builder.Property(p => p.Name).IsRequired().HasMaxLength(150);
            builder.Property(p => p.Sku).IsRequired().HasMaxLength(50);
            builder.Property(p => p.Description).HasMaxLength(1000);
            builder.Property(p => p.Category).HasMaxLength(100);
            builder.Property(p => p.Price).HasColumnType("decimal(18,2)");

            builder.HasIndex(p => p.Sku).IsUnique();
        }
    }
}
```

### F09 · `src/LegacyOrders.Api/Data/Configurations/OrderConfiguration.cs`

```csharp
using LegacyOrders.Api.Models.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace LegacyOrders.Api.Data.Configurations
{
    public class OrderConfiguration : IEntityTypeConfiguration<Order>
    {
        public void Configure(EntityTypeBuilder<Order> builder)
        {
            builder.ToTable("Orders");
            builder.HasKey(o => o.Id);

            builder.Property(o => o.OrderNumber).IsRequired().HasMaxLength(40);
            builder.Property(o => o.TotalAmount).HasColumnType("decimal(18,2)");
            builder.Property(o => o.Notes).HasMaxLength(500);

            builder.HasIndex(o => o.OrderNumber).IsUnique();

            builder.HasOne(o => o.Customer)
                   .WithMany(c => c.Orders)
                   .HasForeignKey(o => o.CustomerId)
                   .OnDelete(DeleteBehavior.Restrict);

            builder.HasMany(o => o.Items)
                   .WithOne(i => i.Order)
                   .HasForeignKey(i => i.OrderId)
                   .OnDelete(DeleteBehavior.Cascade);
        }
    }
}
```

### F10 · `src/LegacyOrders.Api/Data/Configurations/OrderItemConfiguration.cs`

```csharp
using LegacyOrders.Api.Models.Entities;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace LegacyOrders.Api.Data.Configurations
{
    public class OrderItemConfiguration : IEntityTypeConfiguration<OrderItem>
    {
        public void Configure(EntityTypeBuilder<OrderItem> builder)
        {
            builder.ToTable("OrderItems");
            builder.HasKey(i => i.Id);

            builder.Property(i => i.UnitPrice).HasColumnType("decimal(18,2)");
            builder.Property(i => i.LineTotal).HasColumnType("decimal(18,2)");

            builder.HasOne(i => i.Product)
                   .WithMany()
                   .HasForeignKey(i => i.ProductId)
                   .OnDelete(DeleteBehavior.Restrict);
        }
    }
}
```

### F11 · `src/LegacyOrders.Api/Data/DbSeeder.cs`

```csharp
using System;
using System.Linq;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Data
{
    public static class DbSeeder
    {
        public static void Seed(AppDbContext context)
        {
            if (!context.Customers.Any())
            {
                context.Customers.AddRange(
                    new Customer { FirstName = "Asha", LastName = "Rao", Email = "asha.rao@example.com", Phone = "+44 20 7946 0001", AddressLine1 = "12 High Street", City = "London", PostalCode = "EC1A 1BB", Country = "United Kingdom", CreatedOn = DateTime.Now },
                    new Customer { FirstName = "Daniel", LastName = "Okafor", Email = "daniel.okafor@example.com", Phone = "+44 161 496 0002", AddressLine1 = "8 Mill Lane", City = "Manchester", PostalCode = "M1 1AE", Country = "United Kingdom", CreatedOn = DateTime.Now },
                    new Customer { FirstName = "Mei", LastName = "Chen", Email = "mei.chen@example.com", Phone = "+65 6123 0003", AddressLine1 = "21 Orchard Road", City = "Singapore", PostalCode = "238801", Country = "Singapore", CreatedOn = DateTime.Now });
            }

            if (!context.Products.Any())
            {
                context.Products.AddRange(
                    new Product { Name = "Wireless Keyboard", Sku = "KB-1001", Category = "Accessories", Description = "Compact wireless keyboard", Price = 49.99m, StockQuantity = 120, IsActive = true, CreatedOn = DateTime.Now },
                    new Product { Name = "Optical Mouse", Sku = "MS-2001", Category = "Accessories", Description = "Ergonomic optical mouse", Price = 19.99m, StockQuantity = 200, IsActive = true, CreatedOn = DateTime.Now },
                    new Product { Name = "27-inch Monitor", Sku = "MN-3001", Category = "Displays", Description = "27-inch QHD monitor", Price = 279.00m, StockQuantity = 35, IsActive = true, CreatedOn = DateTime.Now },
                    new Product { Name = "USB-C Dock", Sku = "DK-4001", Category = "Accessories", Description = "USB-C docking station", Price = 129.50m, StockQuantity = 60, IsActive = true, CreatedOn = DateTime.Now },
                    new Product { Name = "Noise-Cancelling Headset", Sku = "HS-5001", Category = "Audio", Description = "Over-ear headset", Price = 159.00m, StockQuantity = 40, IsActive = true, CreatedOn = DateTime.Now },
                    new Product { Name = "Legacy Webcam", Sku = "WC-6001", Category = "Video", Description = "Discontinued 720p webcam", Price = 29.00m, StockQuantity = 0, IsActive = false, CreatedOn = DateTime.Now });
            }

            context.SaveChanges();
        }
    }
}
```

## Step C – DTOs (request and response models)

### F12 · `src/LegacyOrders.Api/Models/Dtos/Customers/CustomerDto.cs`

```csharp
using System;

namespace LegacyOrders.Api.Models.Dtos.Customers
{
    public class CustomerDto
    {
        public int Id { get; set; }
        public string FirstName { get; set; }
        public string LastName { get; set; }
        public string FullName { get; set; }
        public string Email { get; set; }
        public string Phone { get; set; }
        public string AddressLine1 { get; set; }
        public string City { get; set; }
        public string PostalCode { get; set; }
        public string Country { get; set; }
        public DateTime CreatedOn { get; set; }
    }
}
```

### F13 · `src/LegacyOrders.Api/Models/Dtos/Customers/CreateCustomerRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Customers
{
    public class CreateCustomerRequest
    {
        public string FirstName { get; set; }
        public string LastName { get; set; }
        public string Email { get; set; }
        public string Phone { get; set; }
        public string AddressLine1 { get; set; }
        public string City { get; set; }
        public string PostalCode { get; set; }
        public string Country { get; set; }
    }
}
```

### F14 · `src/LegacyOrders.Api/Models/Dtos/Customers/UpdateCustomerRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Customers
{
    public class UpdateCustomerRequest
    {
        public string FirstName { get; set; }
        public string LastName { get; set; }
        public string Email { get; set; }
        public string Phone { get; set; }
        public string AddressLine1 { get; set; }
        public string City { get; set; }
        public string PostalCode { get; set; }
        public string Country { get; set; }
    }
}
```

### F15 · `src/LegacyOrders.Api/Models/Dtos/Products/ProductDto.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Products
{
    public class ProductDto
    {
        public int Id { get; set; }
        public string Name { get; set; }
        public string Sku { get; set; }
        public string Description { get; set; }
        public string Category { get; set; }
        public decimal Price { get; set; }
        public int StockQuantity { get; set; }
        public bool IsActive { get; set; }
    }
}
```

### F16 · `src/LegacyOrders.Api/Models/Dtos/Products/CreateProductRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Products
{
    public class CreateProductRequest
    {
        public string Name { get; set; }
        public string Sku { get; set; }
        public string Description { get; set; }
        public string Category { get; set; }
        public decimal Price { get; set; }
        public int StockQuantity { get; set; }
    }
}
```

### F17 · `src/LegacyOrders.Api/Models/Dtos/Products/UpdateProductRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Products
{
    public class UpdateProductRequest
    {
        public string Name { get; set; }
        public string Description { get; set; }
        public string Category { get; set; }
        public decimal Price { get; set; }
        public int StockQuantity { get; set; }
        public bool IsActive { get; set; }
    }
}
```

### F18 · `src/LegacyOrders.Api/Models/Dtos/Orders/OrderDto.cs`

```csharp
using System;
using System.Collections.Generic;

namespace LegacyOrders.Api.Models.Dtos.Orders
{
    public class OrderDto
    {
        public int Id { get; set; }
        public string OrderNumber { get; set; }
        public int CustomerId { get; set; }
        public string CustomerName { get; set; }
        public DateTime OrderDate { get; set; }
        public string Status { get; set; }
        public decimal TotalAmount { get; set; }
        public string Notes { get; set; }
        public List<OrderItemDto> Items { get; set; }
    }
}
```

### F19 · `src/LegacyOrders.Api/Models/Dtos/Orders/OrderItemDto.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Orders
{
    public class OrderItemDto
    {
        public int ProductId { get; set; }
        public string ProductName { get; set; }
        public int Quantity { get; set; }
        public decimal UnitPrice { get; set; }
        public decimal LineTotal { get; set; }
    }
}
```

### F20 · `src/LegacyOrders.Api/Models/Dtos/Orders/CreateOrderRequest.cs`

```csharp
using System.Collections.Generic;

namespace LegacyOrders.Api.Models.Dtos.Orders
{
    public class CreateOrderRequest
    {
        public int CustomerId { get; set; }
        public string Notes { get; set; }
        public List<CreateOrderItemRequest> Items { get; set; }
    }
}
```

### F21 · `src/LegacyOrders.Api/Models/Dtos/Orders/CreateOrderItemRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Orders
{
    public class CreateOrderItemRequest
    {
        public int ProductId { get; set; }
        public int Quantity { get; set; }
    }
}
```

### F22 · `src/LegacyOrders.Api/Models/Dtos/Orders/UpdateOrderStatusRequest.cs`

```csharp
namespace LegacyOrders.Api.Models.Dtos.Orders
{
    public class UpdateOrderStatusRequest
    {
        public string Status { get; set; }
    }
}
```

## Step D – AutoMapper profile

### F23 · `src/LegacyOrders.Api/Mappings/MappingProfile.cs`

```csharp
using AutoMapper;
using LegacyOrders.Api.Models.Dtos.Customers;
using LegacyOrders.Api.Models.Dtos.Orders;
using LegacyOrders.Api.Models.Dtos.Products;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Mappings
{
    public class MappingProfile : Profile
    {
        public MappingProfile()
        {
            // Customers
            CreateMap<Customer, CustomerDto>()
                .ForMember(d => d.FullName, o => o.MapFrom(s => s.FirstName + " " + s.LastName));
            CreateMap<CreateCustomerRequest, Customer>();
            CreateMap<UpdateCustomerRequest, Customer>();

            // Products
            CreateMap<Product, ProductDto>();
            CreateMap<CreateProductRequest, Product>();
            CreateMap<UpdateProductRequest, Product>();

            // Orders
            CreateMap<Order, OrderDto>()
                .ForMember(d => d.CustomerName, o => o.MapFrom(s => s.Customer.FirstName + " " + s.Customer.LastName))
                .ForMember(d => d.Status, o => o.MapFrom(s => s.Status.ToString()));
            CreateMap<OrderItem, OrderItemDto>()
                .ForMember(d => d.ProductName, o => o.MapFrom(s => s.Product.Name));
        }
    }
}
```

## Step E – FluentValidation validators

### F24 · `src/LegacyOrders.Api/Validators/Customers/CreateCustomerRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Customers;

namespace LegacyOrders.Api.Validators.Customers
{
    public class CreateCustomerRequestValidator : AbstractValidator<CreateCustomerRequest>
    {
        public CreateCustomerRequestValidator()
        {
            RuleFor(x => x.FirstName).NotEmpty().MaximumLength(100);
            RuleFor(x => x.LastName).NotEmpty().MaximumLength(100);
            RuleFor(x => x.Email).NotEmpty().EmailAddress().MaximumLength(256);
            RuleFor(x => x.Phone).MaximumLength(30);
            RuleFor(x => x.AddressLine1).MaximumLength(200);
            RuleFor(x => x.City).MaximumLength(100);
            RuleFor(x => x.PostalCode).MaximumLength(20);
            RuleFor(x => x.Country).MaximumLength(100);
        }
    }
}
```

### F25 · `src/LegacyOrders.Api/Validators/Customers/UpdateCustomerRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Customers;

namespace LegacyOrders.Api.Validators.Customers
{
    public class UpdateCustomerRequestValidator : AbstractValidator<UpdateCustomerRequest>
    {
        public UpdateCustomerRequestValidator()
        {
            RuleFor(x => x.FirstName).NotEmpty().MaximumLength(100);
            RuleFor(x => x.LastName).NotEmpty().MaximumLength(100);
            RuleFor(x => x.Email).NotEmpty().EmailAddress().MaximumLength(256);
            RuleFor(x => x.Phone).MaximumLength(30);
            RuleFor(x => x.AddressLine1).MaximumLength(200);
            RuleFor(x => x.City).MaximumLength(100);
            RuleFor(x => x.PostalCode).MaximumLength(20);
            RuleFor(x => x.Country).MaximumLength(100);
        }
    }
}
```

### F26 · `src/LegacyOrders.Api/Validators/Products/CreateProductRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Products;

namespace LegacyOrders.Api.Validators.Products
{
    public class CreateProductRequestValidator : AbstractValidator<CreateProductRequest>
    {
        public CreateProductRequestValidator()
        {
            RuleFor(x => x.Name).NotEmpty().MaximumLength(150);
            RuleFor(x => x.Sku).NotEmpty().MaximumLength(50)
                .Matches("^[A-Z]{2}-[0-9]{4}$").WithMessage("SKU must look like AB-1234.");
            RuleFor(x => x.Description).MaximumLength(1000);
            RuleFor(x => x.Category).MaximumLength(100);
            RuleFor(x => x.Price).GreaterThan(0);
            RuleFor(x => x.StockQuantity).GreaterThanOrEqualTo(0);
        }
    }
}
```

### F27 · `src/LegacyOrders.Api/Validators/Products/UpdateProductRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Products;

namespace LegacyOrders.Api.Validators.Products
{
    public class UpdateProductRequestValidator : AbstractValidator<UpdateProductRequest>
    {
        public UpdateProductRequestValidator()
        {
            RuleFor(x => x.Name).NotEmpty().MaximumLength(150);
            RuleFor(x => x.Description).MaximumLength(1000);
            RuleFor(x => x.Category).MaximumLength(100);
            RuleFor(x => x.Price).GreaterThan(0);
            RuleFor(x => x.StockQuantity).GreaterThanOrEqualTo(0);
        }
    }
}
```

### F28 · `src/LegacyOrders.Api/Validators/Orders/CreateOrderItemRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Orders;

namespace LegacyOrders.Api.Validators.Orders
{
    public class CreateOrderItemRequestValidator : AbstractValidator<CreateOrderItemRequest>
    {
        public CreateOrderItemRequestValidator()
        {
            RuleFor(x => x.ProductId).GreaterThan(0);
            RuleFor(x => x.Quantity).InclusiveBetween(1, 100);
        }
    }
}
```

### F29 · `src/LegacyOrders.Api/Validators/Orders/CreateOrderRequestValidator.cs`

```csharp
using System.Linq;
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Orders;

namespace LegacyOrders.Api.Validators.Orders
{
    public class CreateOrderRequestValidator : AbstractValidator<CreateOrderRequest>
    {
        public CreateOrderRequestValidator()
        {
            RuleFor(x => x.CustomerId).GreaterThan(0);
            RuleFor(x => x.Notes).MaximumLength(500);

            RuleFor(x => x.Items)
                .NotEmpty().WithMessage("An order must contain at least one item.");

            RuleFor(x => x.Items)
                .Must(items => items.Select(i => i.ProductId).Distinct().Count() == items.Count)
                .WithMessage("Each product can appear only once per order.")
                .When(x => x.Items != null && x.Items.Count > 0);

            RuleForEach(x => x.Items).SetValidator(new CreateOrderItemRequestValidator());
        }
    }
}
```

### F30 · `src/LegacyOrders.Api/Validators/Orders/UpdateOrderStatusRequestValidator.cs`

```csharp
using FluentValidation;
using LegacyOrders.Api.Models.Dtos.Orders;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Validators.Orders
{
    public class UpdateOrderStatusRequestValidator : AbstractValidator<UpdateOrderStatusRequest>
    {
        public UpdateOrderStatusRequestValidator()
        {
            RuleFor(x => x.Status)
                .NotEmpty()
                .IsEnumName(typeof(OrderStatus), caseSensitive: false)
                .WithMessage("Status must be one of: Pending, Confirmed, Shipped, Delivered, Cancelled.");
        }
    }
}
```

## Step F – Repositories and Unit of Work

### F31 · `src/LegacyOrders.Api/Repositories/Interfaces/IRepository.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Linq.Expressions;
using System.Threading.Tasks;

namespace LegacyOrders.Api.Repositories.Interfaces
{
    public interface IRepository<T> where T : class
    {
        Task<T> GetByIdAsync(int id);
        Task<IEnumerable<T>> GetAllAsync();
        Task<IEnumerable<T>> FindAsync(Expression<Func<T, bool>> predicate);
        Task<bool> AnyAsync(Expression<Func<T, bool>> predicate);
        Task AddAsync(T entity);
        void Update(T entity);
        void Remove(T entity);
    }
}
```

### F32 · `src/LegacyOrders.Api/Repositories/Interfaces/ICustomerRepository.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Repositories.Interfaces
{
    public interface ICustomerRepository : IRepository<Customer>
    {
        Task<IEnumerable<Customer>> GetAllOrderedByNameAsync();
        Task<Customer> GetByEmailAsync(string email);
        Task<bool> EmailExistsAsync(string email, int? excludeCustomerId = null);
        Task<bool> HasOrdersAsync(int customerId);
    }
}
```

### F33 · `src/LegacyOrders.Api/Repositories/Interfaces/IProductRepository.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Repositories.Interfaces
{
    public interface IProductRepository : IRepository<Product>
    {
        Task<IEnumerable<Product>> GetActiveProductsAsync();
        Task<Product> GetBySkuAsync(string sku);
        Task<IEnumerable<Product>> GetByIdsAsync(IEnumerable<int> ids);
    }
}
```

### F34 · `src/LegacyOrders.Api/Repositories/Interfaces/IOrderRepository.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Repositories.Interfaces
{
    public interface IOrderRepository : IRepository<Order>
    {
        Task<IEnumerable<Order>> GetAllWithDetailsAsync();
        Task<Order> GetByIdWithDetailsAsync(int id);
        Task<IEnumerable<Order>> GetByCustomerIdAsync(int customerId);
    }
}
```

### F35 · `src/LegacyOrders.Api/Repositories/Interfaces/IUnitOfWork.cs`

```csharp
using System.Threading.Tasks;

namespace LegacyOrders.Api.Repositories.Interfaces
{
    public interface IUnitOfWork
    {
        ICustomerRepository Customers { get; }
        IProductRepository Products { get; }
        IOrderRepository Orders { get; }

        Task<int> SaveChangesAsync();
    }
}
```

### F36 · `src/LegacyOrders.Api/Repositories/Implementations/Repository.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using System.Linq.Expressions;
using System.Threading.Tasks;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Repositories.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace LegacyOrders.Api.Repositories.Implementations
{
    public class Repository<T> : IRepository<T> where T : class
    {
        protected readonly AppDbContext Context;
        protected readonly DbSet<T> DbSet;

        public Repository(AppDbContext context)
        {
            Context = context;
            DbSet = context.Set<T>();
        }

        public virtual async Task<T> GetByIdAsync(int id)
        {
            return await DbSet.FindAsync(id);
        }

        public virtual async Task<IEnumerable<T>> GetAllAsync()
        {
            return await DbSet.ToListAsync();
        }

        public virtual async Task<IEnumerable<T>> FindAsync(Expression<Func<T, bool>> predicate)
        {
            return await DbSet.Where(predicate).ToListAsync();
        }

        public virtual async Task<bool> AnyAsync(Expression<Func<T, bool>> predicate)
        {
            return await DbSet.AnyAsync(predicate);
        }

        public virtual async Task AddAsync(T entity)
        {
            await DbSet.AddAsync(entity);
        }

        public virtual void Update(T entity)
        {
            DbSet.Update(entity);
        }

        public virtual void Remove(T entity)
        {
            DbSet.Remove(entity);
        }
    }
}
```

### F37 · `src/LegacyOrders.Api/Repositories/Implementations/CustomerRepository.cs`

```csharp
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace LegacyOrders.Api.Repositories.Implementations
{
    public class CustomerRepository : Repository<Customer>, ICustomerRepository
    {
        public CustomerRepository(AppDbContext context)
            : base(context)
        {
        }

        public async Task<IEnumerable<Customer>> GetAllOrderedByNameAsync()
        {
            return await DbSet
                .OrderBy(c => c.LastName)
                .ThenBy(c => c.FirstName)
                .ToListAsync();
        }

        public async Task<Customer> GetByEmailAsync(string email)
        {
            return await DbSet.FirstOrDefaultAsync(c => c.Email == email);
        }

        public async Task<bool> EmailExistsAsync(string email, int? excludeCustomerId = null)
        {
            return await DbSet.AnyAsync(c => c.Email == email
                && (!excludeCustomerId.HasValue || c.Id != excludeCustomerId.Value));
        }

        public async Task<bool> HasOrdersAsync(int customerId)
        {
            return await Context.Orders.AnyAsync(o => o.CustomerId == customerId);
        }
    }
}
```

### F38 · `src/LegacyOrders.Api/Repositories/Implementations/ProductRepository.cs`

```csharp
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace LegacyOrders.Api.Repositories.Implementations
{
    public class ProductRepository : Repository<Product>, IProductRepository
    {
        public ProductRepository(AppDbContext context)
            : base(context)
        {
        }

        public async Task<IEnumerable<Product>> GetActiveProductsAsync()
        {
            return await DbSet
                .Where(p => p.IsActive)
                .OrderBy(p => p.Name)
                .ToListAsync();
        }

        public async Task<Product> GetBySkuAsync(string sku)
        {
            return await DbSet.FirstOrDefaultAsync(p => p.Sku == sku);
        }

        public async Task<IEnumerable<Product>> GetByIdsAsync(IEnumerable<int> ids)
        {
            var idList = ids.ToList();
            return await DbSet.Where(p => idList.Contains(p.Id)).ToListAsync();
        }
    }
}
```

### F39 · `src/LegacyOrders.Api/Repositories/Implementations/OrderRepository.cs`

```csharp
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using Microsoft.EntityFrameworkCore;

namespace LegacyOrders.Api.Repositories.Implementations
{
    public class OrderRepository : Repository<Order>, IOrderRepository
    {
        public OrderRepository(AppDbContext context)
            : base(context)
        {
        }

        public async Task<IEnumerable<Order>> GetAllWithDetailsAsync()
        {
            return await DbSet
                .Include(o => o.Customer)
                .Include(o => o.Items).ThenInclude(i => i.Product)
                .OrderByDescending(o => o.OrderDate)
                .ToListAsync();
        }

        public async Task<Order> GetByIdWithDetailsAsync(int id)
        {
            return await DbSet
                .Include(o => o.Customer)
                .Include(o => o.Items).ThenInclude(i => i.Product)
                .FirstOrDefaultAsync(o => o.Id == id);
        }

        public async Task<IEnumerable<Order>> GetByCustomerIdAsync(int customerId)
        {
            return await DbSet
                .Include(o => o.Customer)
                .Include(o => o.Items).ThenInclude(i => i.Product)
                .Where(o => o.CustomerId == customerId)
                .OrderByDescending(o => o.OrderDate)
                .ToListAsync();
        }
    }
}
```

### F40 · `src/LegacyOrders.Api/Repositories/Implementations/UnitOfWork.cs`

```csharp
using System.Threading.Tasks;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Repositories.Interfaces;

namespace LegacyOrders.Api.Repositories.Implementations
{
    public class UnitOfWork : IUnitOfWork
    {
        private readonly AppDbContext _context;

        public UnitOfWork(
            AppDbContext context,
            ICustomerRepository customers,
            IProductRepository products,
            IOrderRepository orders)
        {
            _context = context;
            Customers = customers;
            Products = products;
            Orders = orders;
        }

        public ICustomerRepository Customers { get; }
        public IProductRepository Products { get; }
        public IOrderRepository Orders { get; }

        public async Task<int> SaveChangesAsync()
        {
            return await _context.SaveChangesAsync();
        }
    }
}
```

## Step G – Exceptions and error-handling middleware

### F41 · `src/LegacyOrders.Api/Exceptions/NotFoundException.cs`

```csharp
using System;

namespace LegacyOrders.Api.Exceptions
{
    public class NotFoundException : Exception
    {
        public NotFoundException(string message)
            : base(message)
        {
        }
    }
}
```

### F42 · `src/LegacyOrders.Api/Exceptions/BusinessRuleException.cs`

```csharp
using System;

namespace LegacyOrders.Api.Exceptions
{
    public class BusinessRuleException : Exception
    {
        public BusinessRuleException(string message)
            : base(message)
        {
        }
    }
}
```

### F43 · `src/LegacyOrders.Api/Middleware/ExceptionHandlingMiddleware.cs`

```csharp
using System;
using System.Net;
using System.Text.Json;
using System.Threading.Tasks;
using LegacyOrders.Api.Exceptions;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Logging;

namespace LegacyOrders.Api.Middleware
{
    public class ExceptionHandlingMiddleware
    {
        private readonly RequestDelegate _next;
        private readonly ILogger<ExceptionHandlingMiddleware> _logger;

        public ExceptionHandlingMiddleware(RequestDelegate next, ILogger<ExceptionHandlingMiddleware> logger)
        {
            _next = next;
            _logger = logger;
        }

        public async Task Invoke(HttpContext context)
        {
            try
            {
                await _next(context);
            }
            catch (NotFoundException ex)
            {
                await WriteErrorAsync(context, HttpStatusCode.NotFound, ex.Message);
            }
            catch (BusinessRuleException ex)
            {
                await WriteErrorAsync(context, HttpStatusCode.BadRequest, ex.Message);
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Unhandled exception while processing {Path}", context.Request.Path);
                await WriteErrorAsync(context, HttpStatusCode.InternalServerError, "An unexpected error occurred.");
            }
        }

        private static Task WriteErrorAsync(HttpContext context, HttpStatusCode statusCode, string message)
        {
            context.Response.ContentType = "application/json";
            context.Response.StatusCode = (int)statusCode;

            var payload = JsonSerializer.Serialize(new { error = message });
            return context.Response.WriteAsync(payload);
        }
    }
}
```

## Step H – Business services

### F44 · `src/LegacyOrders.Api/Services/Interfaces/ICustomerService.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Customers;

namespace LegacyOrders.Api.Services.Interfaces
{
    public interface ICustomerService
    {
        Task<IEnumerable<CustomerDto>> GetAllAsync();
        Task<CustomerDto> GetByIdAsync(int id);
        Task<CustomerDto> CreateAsync(CreateCustomerRequest request);
        Task<CustomerDto> UpdateAsync(int id, UpdateCustomerRequest request);
        Task DeleteAsync(int id);
    }
}
```

### F45 · `src/LegacyOrders.Api/Services/Interfaces/IProductService.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Products;

namespace LegacyOrders.Api.Services.Interfaces
{
    public interface IProductService
    {
        Task<IEnumerable<ProductDto>> GetAllAsync(bool includeInactive);
        Task<ProductDto> GetByIdAsync(int id);
        Task<ProductDto> CreateAsync(CreateProductRequest request);
        Task<ProductDto> UpdateAsync(int id, UpdateProductRequest request);
        Task DeactivateAsync(int id);
    }
}
```

### F46 · `src/LegacyOrders.Api/Services/Interfaces/IOrderService.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Orders;

namespace LegacyOrders.Api.Services.Interfaces
{
    public interface IOrderService
    {
        Task<IEnumerable<OrderDto>> GetAllAsync();
        Task<OrderDto> GetByIdAsync(int id);
        Task<IEnumerable<OrderDto>> GetByCustomerAsync(int customerId);
        Task<OrderDto> CreateAsync(CreateOrderRequest request);
        Task<OrderDto> UpdateStatusAsync(int id, UpdateOrderStatusRequest request);
        Task<OrderDto> CancelAsync(int id);
    }
}
```

### F47 · `src/LegacyOrders.Api/Services/Interfaces/IEmailNotificationService.cs`

```csharp
using LegacyOrders.Api.Models.Entities;

namespace LegacyOrders.Api.Services.Interfaces
{
    public interface IEmailNotificationService
    {
        void SendOrderConfirmation(Order order, Customer customer);
        void SendOrderStatusChanged(Order order, Customer customer);
    }
}
```

### F48 · `src/LegacyOrders.Api/Services/Implementations/CustomerService.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using AutoMapper;
using LegacyOrders.Api.Exceptions;
using LegacyOrders.Api.Models.Dtos.Customers;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using LegacyOrders.Api.Services.Interfaces;

namespace LegacyOrders.Api.Services.Implementations
{
    public class CustomerService : ICustomerService
    {
        private readonly IUnitOfWork _unitOfWork;
        private readonly IMapper _mapper;

        public CustomerService(IUnitOfWork unitOfWork, IMapper mapper)
        {
            _unitOfWork = unitOfWork;
            _mapper = mapper;
        }

        public async Task<IEnumerable<CustomerDto>> GetAllAsync()
        {
            var customers = await _unitOfWork.Customers.GetAllOrderedByNameAsync();
            return _mapper.Map<IEnumerable<CustomerDto>>(customers);
        }

        public async Task<CustomerDto> GetByIdAsync(int id)
        {
            var customer = await GetCustomerOrThrowAsync(id);
            return _mapper.Map<CustomerDto>(customer);
        }

        public async Task<CustomerDto> CreateAsync(CreateCustomerRequest request)
        {
            if (await _unitOfWork.Customers.EmailExistsAsync(request.Email))
            {
                throw new BusinessRuleException("A customer with e-mail '" + request.Email + "' already exists.");
            }

            var customer = _mapper.Map<Customer>(request);
            customer.CreatedOn = DateTime.Now;

            await _unitOfWork.Customers.AddAsync(customer);
            await _unitOfWork.SaveChangesAsync();

            return _mapper.Map<CustomerDto>(customer);
        }

        public async Task<CustomerDto> UpdateAsync(int id, UpdateCustomerRequest request)
        {
            var customer = await GetCustomerOrThrowAsync(id);

            if (await _unitOfWork.Customers.EmailExistsAsync(request.Email, id))
            {
                throw new BusinessRuleException("A customer with e-mail '" + request.Email + "' already exists.");
            }

            _mapper.Map(request, customer);
            customer.ModifiedOn = DateTime.Now;

            _unitOfWork.Customers.Update(customer);
            await _unitOfWork.SaveChangesAsync();

            return _mapper.Map<CustomerDto>(customer);
        }

        public async Task DeleteAsync(int id)
        {
            var customer = await GetCustomerOrThrowAsync(id);

            if (await _unitOfWork.Customers.HasOrdersAsync(id))
            {
                throw new BusinessRuleException("Customer " + id + " has orders and cannot be deleted.");
            }

            _unitOfWork.Customers.Remove(customer);
            await _unitOfWork.SaveChangesAsync();
        }

        private async Task<Customer> GetCustomerOrThrowAsync(int id)
        {
            var customer = await _unitOfWork.Customers.GetByIdAsync(id);
            if (customer == null)
            {
                throw new NotFoundException("Customer " + id + " was not found.");
            }

            return customer;
        }
    }
}
```

### F49 · `src/LegacyOrders.Api/Services/Implementations/ProductService.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using AutoMapper;
using LegacyOrders.Api.Exceptions;
using LegacyOrders.Api.Models.Dtos.Products;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using LegacyOrders.Api.Services.Interfaces;

namespace LegacyOrders.Api.Services.Implementations
{
    public class ProductService : IProductService
    {
        private readonly IUnitOfWork _unitOfWork;
        private readonly IMapper _mapper;

        public ProductService(IUnitOfWork unitOfWork, IMapper mapper)
        {
            _unitOfWork = unitOfWork;
            _mapper = mapper;
        }

        public async Task<IEnumerable<ProductDto>> GetAllAsync(bool includeInactive)
        {
            var products = includeInactive
                ? await _unitOfWork.Products.GetAllAsync()
                : await _unitOfWork.Products.GetActiveProductsAsync();

            return _mapper.Map<IEnumerable<ProductDto>>(products);
        }

        public async Task<ProductDto> GetByIdAsync(int id)
        {
            var product = await GetProductOrThrowAsync(id);
            return _mapper.Map<ProductDto>(product);
        }

        public async Task<ProductDto> CreateAsync(CreateProductRequest request)
        {
            var existing = await _unitOfWork.Products.GetBySkuAsync(request.Sku);
            if (existing != null)
            {
                throw new BusinessRuleException("A product with SKU '" + request.Sku + "' already exists.");
            }

            var product = _mapper.Map<Product>(request);
            product.IsActive = true;
            product.CreatedOn = DateTime.Now;

            await _unitOfWork.Products.AddAsync(product);
            await _unitOfWork.SaveChangesAsync();

            return _mapper.Map<ProductDto>(product);
        }

        public async Task<ProductDto> UpdateAsync(int id, UpdateProductRequest request)
        {
            var product = await GetProductOrThrowAsync(id);

            _mapper.Map(request, product);
            product.ModifiedOn = DateTime.Now;

            _unitOfWork.Products.Update(product);
            await _unitOfWork.SaveChangesAsync();

            return _mapper.Map<ProductDto>(product);
        }

        // Products are never physically deleted; they are flagged inactive.
        public async Task DeactivateAsync(int id)
        {
            var product = await GetProductOrThrowAsync(id);

            product.IsActive = false;
            product.ModifiedOn = DateTime.Now;

            _unitOfWork.Products.Update(product);
            await _unitOfWork.SaveChangesAsync();
        }

        private async Task<Product> GetProductOrThrowAsync(int id)
        {
            var product = await _unitOfWork.Products.GetByIdAsync(id);
            if (product == null)
            {
                throw new NotFoundException("Product " + id + " was not found.");
            }

            return product;
        }
    }
}
```

### F50 · `src/LegacyOrders.Api/Services/Implementations/OrderService.cs`

```csharp
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using AutoMapper;
using LegacyOrders.Api.Exceptions;
using LegacyOrders.Api.Models.Dtos.Orders;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Repositories.Interfaces;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.Extensions.Logging;

namespace LegacyOrders.Api.Services.Implementations
{
    public class OrderService : IOrderService
    {
        private static readonly Dictionary<OrderStatus, OrderStatus[]> AllowedTransitions =
            new Dictionary<OrderStatus, OrderStatus[]>
            {
                { OrderStatus.Pending,   new[] { OrderStatus.Confirmed, OrderStatus.Cancelled } },
                { OrderStatus.Confirmed, new[] { OrderStatus.Shipped, OrderStatus.Cancelled } },
                { OrderStatus.Shipped,   new[] { OrderStatus.Delivered } },
                { OrderStatus.Delivered, new OrderStatus[0] },
                { OrderStatus.Cancelled, new OrderStatus[0] }
            };

        private readonly IUnitOfWork _unitOfWork;
        private readonly IMapper _mapper;
        private readonly IEmailNotificationService _emailNotificationService;
        private readonly ILogger<OrderService> _logger;

        public OrderService(
            IUnitOfWork unitOfWork,
            IMapper mapper,
            IEmailNotificationService emailNotificationService,
            ILogger<OrderService> logger)
        {
            _unitOfWork = unitOfWork;
            _mapper = mapper;
            _emailNotificationService = emailNotificationService;
            _logger = logger;
        }

        public async Task<IEnumerable<OrderDto>> GetAllAsync()
        {
            var orders = await _unitOfWork.Orders.GetAllWithDetailsAsync();
            return _mapper.Map<IEnumerable<OrderDto>>(orders);
        }

        public async Task<OrderDto> GetByIdAsync(int id)
        {
            var order = await GetOrderOrThrowAsync(id);
            return _mapper.Map<OrderDto>(order);
        }

        public async Task<IEnumerable<OrderDto>> GetByCustomerAsync(int customerId)
        {
            var customer = await _unitOfWork.Customers.GetByIdAsync(customerId);
            if (customer == null)
            {
                throw new NotFoundException("Customer " + customerId + " was not found.");
            }

            var orders = await _unitOfWork.Orders.GetByCustomerIdAsync(customerId);
            return _mapper.Map<IEnumerable<OrderDto>>(orders);
        }

        public async Task<OrderDto> CreateAsync(CreateOrderRequest request)
        {
            var customer = await _unitOfWork.Customers.GetByIdAsync(request.CustomerId);
            if (customer == null)
            {
                throw new NotFoundException("Customer " + request.CustomerId + " was not found.");
            }

            var productIds = request.Items.Select(i => i.ProductId).Distinct().ToList();
            var products = (await _unitOfWork.Products.GetByIdsAsync(productIds)).ToDictionary(p => p.Id);

            var order = new Order
            {
                OrderNumber = GenerateOrderNumber(),
                CustomerId = customer.Id,
                OrderDate = DateTime.Now,
                Status = OrderStatus.Pending,
                Notes = request.Notes
            };

            foreach (var item in request.Items)
            {
                Product product;
                if (!products.TryGetValue(item.ProductId, out product) || !product.IsActive)
                {
                    throw new NotFoundException("Product " + item.ProductId + " was not found.");
                }

                if (product.StockQuantity < item.Quantity)
                {
                    throw new BusinessRuleException("Insufficient stock for '" + product.Name + "'. Available: " + product.StockQuantity + ".");
                }

                product.StockQuantity -= item.Quantity;
                product.ModifiedOn = DateTime.Now;

                order.Items.Add(new OrderItem
                {
                    ProductId = product.Id,
                    Quantity = item.Quantity,
                    UnitPrice = product.Price,
                    LineTotal = product.Price * item.Quantity
                });
            }

            order.TotalAmount = order.Items.Sum(i => i.LineTotal);

            await _unitOfWork.Orders.AddAsync(order);
            await _unitOfWork.SaveChangesAsync();

            _logger.LogInformation("Order {OrderNumber} created for customer {CustomerId}", order.OrderNumber, customer.Id);

            // The customer waits for the e-mail to be sent before the API responds.
            _emailNotificationService.SendOrderConfirmation(order, customer);

            var created = await _unitOfWork.Orders.GetByIdWithDetailsAsync(order.Id);
            return _mapper.Map<OrderDto>(created);
        }

        public async Task<OrderDto> UpdateStatusAsync(int id, UpdateOrderStatusRequest request)
        {
            var order = await GetOrderOrThrowAsync(id);
            var newStatus = (OrderStatus)Enum.Parse(typeof(OrderStatus), request.Status, true);

            if (newStatus == OrderStatus.Cancelled)
            {
                return await CancelAsync(id);
            }

            if (!AllowedTransitions[order.Status].Contains(newStatus))
            {
                throw new BusinessRuleException("Cannot change order status from " + order.Status + " to " + newStatus + ".");
            }

            order.Status = newStatus;
            order.ModifiedOn = DateTime.Now;

            _unitOfWork.Orders.Update(order);
            await _unitOfWork.SaveChangesAsync();

            _emailNotificationService.SendOrderStatusChanged(order, order.Customer);

            return _mapper.Map<OrderDto>(order);
        }

        public async Task<OrderDto> CancelAsync(int id)
        {
            var order = await GetOrderOrThrowAsync(id);

            if (!AllowedTransitions[order.Status].Contains(OrderStatus.Cancelled))
            {
                throw new BusinessRuleException("Order " + order.OrderNumber + " cannot be cancelled when it is " + order.Status + ".");
            }

            // Put the reserved stock back.
            foreach (var item in order.Items)
            {
                item.Product.StockQuantity += item.Quantity;
                item.Product.ModifiedOn = DateTime.Now;
            }

            order.Status = OrderStatus.Cancelled;
            order.ModifiedOn = DateTime.Now;

            _unitOfWork.Orders.Update(order);
            await _unitOfWork.SaveChangesAsync();

            _emailNotificationService.SendOrderStatusChanged(order, order.Customer);

            return _mapper.Map<OrderDto>(order);
        }

        private async Task<Order> GetOrderOrThrowAsync(int id)
        {
            var order = await _unitOfWork.Orders.GetByIdWithDetailsAsync(id);
            if (order == null)
            {
                throw new NotFoundException("Order " + id + " was not found.");
            }

            return order;
        }

        private static string GenerateOrderNumber()
        {
            return "ORD-" + DateTime.Now.ToString("yyyyMMddHHmmss") + "-" + new Random().Next(1000, 9999);
        }
    }
}
```

### F51 · `src/LegacyOrders.Api/Services/Implementations/EmailNotificationService.cs`

```csharp
using System.Threading;
using LegacyOrders.Api.Models.Entities;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;

namespace LegacyOrders.Api.Services.Implementations
{
    // Simulates sending e-mail through an SMTP server, inside the same request as the order.
    public class EmailNotificationService : IEmailNotificationService
    {
        private readonly IConfiguration _configuration;
        private readonly ILogger<EmailNotificationService> _logger;

        public EmailNotificationService(IConfiguration configuration, ILogger<EmailNotificationService> logger)
        {
            _configuration = configuration;
            _logger = logger;
        }

        public void SendOrderConfirmation(Order order, Customer customer)
        {
            Send(customer.Email,
                 "Order " + order.OrderNumber + " received",
                 "Thank you " + customer.FirstName + ", your order total is " + order.TotalAmount.ToString("0.00") + ".");
        }

        public void SendOrderStatusChanged(Order order, Customer customer)
        {
            Send(customer.Email,
                 "Order " + order.OrderNumber + " is now " + order.Status,
                 "Hello " + customer.FirstName + ", your order status changed to " + order.Status + ".");
        }

        private void Send(string to, string subject, string body)
        {
            var smtpHost = _configuration["Email:SmtpHost"];
            var from = _configuration["Email:FromAddress"];

            // Pretend the SMTP round trip takes half a second.
            Thread.Sleep(500);

            _logger.LogInformation("E-mail sent via {SmtpHost} from {From} to {To}: {Subject} | {Body}",
                smtpHost, from, to, subject, body);
        }
    }
}
```

## Step I – Controllers

### F52 · `src/LegacyOrders.Api/Controllers/CustomersController.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Customers;
using LegacyOrders.Api.Models.Dtos.Orders;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace LegacyOrders.Api.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class CustomersController : ControllerBase
    {
        private readonly ICustomerService _customerService;
        private readonly IOrderService _orderService;

        public CustomersController(ICustomerService customerService, IOrderService orderService)
        {
            _customerService = customerService;
            _orderService = orderService;
        }

        [HttpGet]
        [ProducesResponseType(typeof(IEnumerable<CustomerDto>), StatusCodes.Status200OK)]
        public async Task<IActionResult> GetAll()
        {
            var customers = await _customerService.GetAllAsync();
            return Ok(customers);
        }

        [HttpGet("{id:int}")]
        [ProducesResponseType(typeof(CustomerDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> GetById(int id)
        {
            var customer = await _customerService.GetByIdAsync(id);
            return Ok(customer);
        }

        [HttpGet("{id:int}/orders")]
        [ProducesResponseType(typeof(IEnumerable<OrderDto>), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> GetOrders(int id)
        {
            var orders = await _orderService.GetByCustomerAsync(id);
            return Ok(orders);
        }

        [HttpPost]
        [ProducesResponseType(typeof(CustomerDto), StatusCodes.Status201Created)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        public async Task<IActionResult> Create([FromBody] CreateCustomerRequest request)
        {
            var created = await _customerService.CreateAsync(request);
            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }

        [HttpPut("{id:int}")]
        [ProducesResponseType(typeof(CustomerDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Update(int id, [FromBody] UpdateCustomerRequest request)
        {
            var updated = await _customerService.UpdateAsync(id, request);
            return Ok(updated);
        }

        [HttpDelete("{id:int}")]
        [ProducesResponseType(StatusCodes.Status204NoContent)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Delete(int id)
        {
            await _customerService.DeleteAsync(id);
            return NoContent();
        }
    }
}
```

### F53 · `src/LegacyOrders.Api/Controllers/ProductsController.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Products;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace LegacyOrders.Api.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class ProductsController : ControllerBase
    {
        private readonly IProductService _productService;

        public ProductsController(IProductService productService)
        {
            _productService = productService;
        }

        [HttpGet]
        [ProducesResponseType(typeof(IEnumerable<ProductDto>), StatusCodes.Status200OK)]
        public async Task<IActionResult> GetAll([FromQuery] bool includeInactive = false)
        {
            var products = await _productService.GetAllAsync(includeInactive);
            return Ok(products);
        }

        [HttpGet("{id:int}")]
        [ProducesResponseType(typeof(ProductDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> GetById(int id)
        {
            var product = await _productService.GetByIdAsync(id);
            return Ok(product);
        }

        [HttpPost]
        [ProducesResponseType(typeof(ProductDto), StatusCodes.Status201Created)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        public async Task<IActionResult> Create([FromBody] CreateProductRequest request)
        {
            var created = await _productService.CreateAsync(request);
            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }

        [HttpPut("{id:int}")]
        [ProducesResponseType(typeof(ProductDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Update(int id, [FromBody] UpdateProductRequest request)
        {
            var updated = await _productService.UpdateAsync(id, request);
            return Ok(updated);
        }

        [HttpDelete("{id:int}")]
        [ProducesResponseType(StatusCodes.Status204NoContent)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Deactivate(int id)
        {
            await _productService.DeactivateAsync(id);
            return NoContent();
        }
    }
}
```

### F54 · `src/LegacyOrders.Api/Controllers/OrdersController.cs`

```csharp
using System.Collections.Generic;
using System.Threading.Tasks;
using LegacyOrders.Api.Models.Dtos.Orders;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;

namespace LegacyOrders.Api.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class OrdersController : ControllerBase
    {
        private readonly IOrderService _orderService;

        public OrdersController(IOrderService orderService)
        {
            _orderService = orderService;
        }

        [HttpGet]
        [ProducesResponseType(typeof(IEnumerable<OrderDto>), StatusCodes.Status200OK)]
        public async Task<IActionResult> GetAll()
        {
            var orders = await _orderService.GetAllAsync();
            return Ok(orders);
        }

        [HttpGet("{id:int}")]
        [ProducesResponseType(typeof(OrderDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> GetById(int id)
        {
            var order = await _orderService.GetByIdAsync(id);
            return Ok(order);
        }

        [HttpPost]
        [ProducesResponseType(typeof(OrderDto), StatusCodes.Status201Created)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Create([FromBody] CreateOrderRequest request)
        {
            var created = await _orderService.CreateAsync(request);
            return CreatedAtAction(nameof(GetById), new { id = created.Id }, created);
        }

        [HttpPut("{id:int}/status")]
        [ProducesResponseType(typeof(OrderDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> UpdateStatus(int id, [FromBody] UpdateOrderStatusRequest request)
        {
            var updated = await _orderService.UpdateStatusAsync(id, request);
            return Ok(updated);
        }

        [HttpPost("{id:int}/cancel")]
        [ProducesResponseType(typeof(OrderDto), StatusCodes.Status200OK)]
        [ProducesResponseType(StatusCodes.Status400BadRequest)]
        [ProducesResponseType(StatusCodes.Status404NotFound)]
        public async Task<IActionResult> Cancel(int id)
        {
            var cancelled = await _orderService.CancelAsync(id);
            return Ok(cancelled);
        }
    }
}
```

## Step J – Startup and Program

### F55 · `src/LegacyOrders.Api/Startup.cs`

```csharp
using FluentValidation;
using FluentValidation.AspNetCore;
using LegacyOrders.Api.Data;
using LegacyOrders.Api.Middleware;
using LegacyOrders.Api.Repositories.Implementations;
using LegacyOrders.Api.Repositories.Interfaces;
using LegacyOrders.Api.Services.Implementations;
using LegacyOrders.Api.Services.Interfaces;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.OpenApi.Models;

namespace LegacyOrders.Api
{
    public class Startup
    {
        private const string ReactCorsPolicy = "AllowReactApp";

        public Startup(IConfiguration configuration)
        {
            Configuration = configuration;
        }

        public IConfiguration Configuration { get; }

        public void ConfigureServices(IServiceCollection services)
        {
            // Data access
            services.AddDbContext<AppDbContext>(options =>
                options.UseSqlServer(Configuration.GetConnectionString("DefaultConnection")));

            // Repositories + Unit of Work
            services.AddScoped(typeof(IRepository<>), typeof(Repository<>));
            services.AddScoped<ICustomerRepository, CustomerRepository>();
            services.AddScoped<IProductRepository, ProductRepository>();
            services.AddScoped<IOrderRepository, OrderRepository>();
            services.AddScoped<IUnitOfWork, UnitOfWork>();

            // Business services
            services.AddScoped<ICustomerService, CustomerService>();
            services.AddScoped<IProductService, ProductService>();
            services.AddScoped<IOrderService, OrderService>();
            services.AddScoped<IEmailNotificationService, EmailNotificationService>();

            // AutoMapper profiles + FluentValidation validators from this assembly
            services.AddAutoMapper(typeof(Startup));
            services.AddControllers();
            services.AddFluentValidationAutoValidation();
            services.AddValidatorsFromAssemblyContaining<Startup>();

            services.AddCors(options =>
            {
                options.AddPolicy(ReactCorsPolicy, policy =>
                    policy.WithOrigins(Configuration["Cors:AllowedOrigin"])
                          .AllowAnyHeader()
                          .AllowAnyMethod());
            });

            services.AddSwaggerGen(c =>
            {
                c.SwaggerDoc("v1", new OpenApiInfo { Title = "LegacyOrders API", Version = "v1" });
            });
        }

        public void Configure(IApplicationBuilder app, IWebHostEnvironment env)
        {
            app.UseMiddleware<ExceptionHandlingMiddleware>();

            if (env.IsDevelopment())
            {
                app.UseSwagger();
                app.UseSwaggerUI(c => c.SwaggerEndpoint("/swagger/v1/swagger.json", "LegacyOrders API v1"));
            }

            app.UseRouting();
            app.UseCors(ReactCorsPolicy);
            app.UseAuthorization();

            app.UseEndpoints(endpoints =>
            {
                endpoints.MapControllers();
            });
        }
    }
}
```

### F56 · `src/LegacyOrders.Api/Program.cs`

```csharp
using LegacyOrders.Api.Data;
using Microsoft.AspNetCore.Hosting;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace LegacyOrders.Api
{
    public class Program
    {
        public static void Main(string[] args)
        {
            var host = CreateHostBuilder(args).Build();

            // Apply pending EF Core migrations and seed sample data on start-up.
            using (var scope = host.Services.CreateScope())
            {
                var context = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                context.Database.Migrate();
                DbSeeder.Seed(context);
            }

            host.Run();
        }

        public static IHostBuilder CreateHostBuilder(string[] args) =>
            Host.CreateDefaultBuilder(args)
                .ConfigureWebHostDefaults(webBuilder =>
                {
                    webBuilder.UseStartup<Startup>();
                });
    }
}
```

## Step K – React client source

### F57 · `client/src/index.js`

```javascript
import React from 'react';
import ReactDOM from 'react-dom/client';
import { BrowserRouter } from 'react-router-dom';
import App from './App';
import './App.css';

const root = ReactDOM.createRoot(document.getElementById('root'));
root.render(
  <React.StrictMode>
    <BrowserRouter>
      <App />
    </BrowserRouter>
  </React.StrictMode>
);
```

### F58 · `client/src/App.js`

```javascript
import React from 'react';
import { NavLink, Navigate, Route, Routes } from 'react-router-dom';
import CustomersPage from './pages/CustomersPage';
import ProductsPage from './pages/ProductsPage';
import OrdersPage from './pages/OrdersPage';
import CreateOrderPage from './pages/CreateOrderPage';

function App() {
  return (
    <div className="app">
      <header className="app-header">
        <h1>LegacyOrders</h1>
        <nav>
          <NavLink to="/customers">Customers</NavLink>
          <NavLink to="/products">Products</NavLink>
          <NavLink to="/orders">Orders</NavLink>
          <NavLink to="/orders/new">New order</NavLink>
        </nav>
      </header>

      <main>
        <Routes>
          <Route path="/" element={<Navigate to="/customers" replace />} />
          <Route path="/customers" element={<CustomersPage />} />
          <Route path="/products" element={<ProductsPage />} />
          <Route path="/orders" element={<OrdersPage />} />
          <Route path="/orders/new" element={<CreateOrderPage />} />
        </Routes>
      </main>
    </div>
  );
}

export default App;
```

### F59 · `client/src/components/ErrorMessage.js`

```javascript
import React from 'react';

function ErrorMessage({ message }) {
  if (!message) {
    return null;
  }
  return <div className="error">{message}</div>;
}

export default ErrorMessage;
```

### F60 · `client/src/services/apiClient.js`

```javascript
const API_BASE_URL = process.env.REACT_APP_API_BASE_URL || 'http://localhost:5080/api';

// Turns the API's error shapes into one readable message:
//  - legacy middleware:        { "error": "..." }
//  - [ApiController] 400s:     { "errors": { "Field": ["..."] } }
async function readError(response) {
  try {
    const body = await response.json();
    if (body.error) {
      return body.error;
    }
    if (body.errors) {
      return Object.values(body.errors).flat().join('\n');
    }
    return body.title || response.statusText;
  } catch {
    return response.statusText || 'Request failed';
  }
}

async function request(path, options = {}) {
  const response = await fetch(API_BASE_URL + path, {
    headers: { 'Content-Type': 'application/json' },
    ...options
  });

  if (!response.ok) {
    throw new Error(await readError(response));
  }

  if (response.status === 204) {
    return null;
  }
  return response.json();
}

const apiClient = {
  get: (path) => request(path),
  post: (path, data) => request(path, { method: 'POST', body: data ? JSON.stringify(data) : undefined }),
  put: (path, data) => request(path, { method: 'PUT', body: JSON.stringify(data) }),
  remove: (path) => request(path, { method: 'DELETE' })
};

export default apiClient;
```

### F61 · `client/src/services/customerService.js`

```javascript
import apiClient from './apiClient';

const customerService = {
  getAll: () => apiClient.get('/customers'),
  getById: (id) => apiClient.get(`/customers/${id}`),
  getOrders: (id) => apiClient.get(`/customers/${id}/orders`),
  create: (customer) => apiClient.post('/customers', customer),
  update: (id, customer) => apiClient.put(`/customers/${id}`, customer),
  remove: (id) => apiClient.remove(`/customers/${id}`)
};

export default customerService;
```

### F62 · `client/src/services/productService.js`

```javascript
import apiClient from './apiClient';

const productService = {
  getAll: (includeInactive = false) => apiClient.get(`/products?includeInactive=${includeInactive}`),
  getById: (id) => apiClient.get(`/products/${id}`),
  create: (product) => apiClient.post('/products', product),
  update: (id, product) => apiClient.put(`/products/${id}`, product),
  deactivate: (id) => apiClient.remove(`/products/${id}`)
};

export default productService;
```

### F63 · `client/src/services/orderService.js`

```javascript
import apiClient from './apiClient';

const orderService = {
  getAll: () => apiClient.get('/orders'),
  getById: (id) => apiClient.get(`/orders/${id}`),
  create: (order) => apiClient.post('/orders', order),
  updateStatus: (id, status) => apiClient.put(`/orders/${id}/status`, { status }),
  cancel: (id) => apiClient.post(`/orders/${id}/cancel`)
};

export default orderService;
```

### F64 · `client/src/pages/CustomersPage.js`

```javascript
import React, { useCallback, useEffect, useState } from 'react';
import customerService from '../services/customerService';
import ErrorMessage from '../components/ErrorMessage';

const emptyCustomer = {
  firstName: '',
  lastName: '',
  email: '',
  phone: '',
  addressLine1: '',
  city: '',
  postalCode: '',
  country: ''
};

function CustomersPage() {
  const [customers, setCustomers] = useState([]);
  const [form, setForm] = useState(emptyCustomer);
  const [error, setError] = useState('');

  const loadCustomers = useCallback(async () => {
    try {
      setCustomers(await customerService.getAll());
    } catch (e) {
      setError(e.message);
    }
  }, []);

  useEffect(() => {
    loadCustomers();
  }, [loadCustomers]);

  const handleChange = (e) => setForm({ ...form, [e.target.name]: e.target.value });

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    try {
      await customerService.create(form);
      setForm(emptyCustomer);
      await loadCustomers();
    } catch (err) {
      setError(err.message);
    }
  };

  const handleDelete = async (id) => {
    setError('');
    try {
      await customerService.remove(id);
      await loadCustomers();
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <div>
      <h2>Customers</h2>
      <ErrorMessage message={error} />

      <div className="card">
        <h3>Add customer</h3>
        <form onSubmit={handleSubmit}>
          <div className="row">
            <input name="firstName" placeholder="First name" value={form.firstName} onChange={handleChange} />
            <input name="lastName" placeholder="Last name" value={form.lastName} onChange={handleChange} />
            <input name="email" placeholder="E-mail" value={form.email} onChange={handleChange} />
            <input name="phone" placeholder="Phone" value={form.phone} onChange={handleChange} />
          </div>
          <div className="row">
            <input name="addressLine1" placeholder="Address" value={form.addressLine1} onChange={handleChange} />
            <input name="city" placeholder="City" value={form.city} onChange={handleChange} />
            <input name="postalCode" placeholder="Postal code" value={form.postalCode} onChange={handleChange} />
            <input name="country" placeholder="Country" value={form.country} onChange={handleChange} />
          </div>
          <button type="submit">Save customer</button>
        </form>
      </div>

      <div className="card">
        <table>
          <thead>
            <tr>
              <th>Id</th>
              <th>Name</th>
              <th>E-mail</th>
              <th>City</th>
              <th>Country</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {customers.map((c) => (
              <tr key={c.id}>
                <td>{c.id}</td>
                <td>{c.fullName}</td>
                <td>{c.email}</td>
                <td>{c.city}</td>
                <td>{c.country}</td>
                <td>
                  <button className="danger" onClick={() => handleDelete(c.id)}>Delete</button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {customers.length === 0 && <p className="muted">No customers yet.</p>}
      </div>
    </div>
  );
}

export default CustomersPage;
```

### F65 · `client/src/pages/ProductsPage.js`

```javascript
import React, { useCallback, useEffect, useState } from 'react';
import productService from '../services/productService';
import ErrorMessage from '../components/ErrorMessage';

const emptyProduct = {
  name: '',
  sku: '',
  category: '',
  description: '',
  price: '',
  stockQuantity: ''
};

function ProductsPage() {
  const [products, setProducts] = useState([]);
  const [includeInactive, setIncludeInactive] = useState(false);
  const [form, setForm] = useState(emptyProduct);
  const [error, setError] = useState('');

  const loadProducts = useCallback(async () => {
    try {
      setProducts(await productService.getAll(includeInactive));
    } catch (e) {
      setError(e.message);
    }
  }, [includeInactive]);

  useEffect(() => {
    loadProducts();
  }, [loadProducts]);

  const handleChange = (e) => setForm({ ...form, [e.target.name]: e.target.value });

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    try {
      await productService.create({
        ...form,
        price: Number(form.price),
        stockQuantity: Number(form.stockQuantity)
      });
      setForm(emptyProduct);
      await loadProducts();
    } catch (err) {
      setError(err.message);
    }
  };

  const handleDeactivate = async (id) => {
    setError('');
    try {
      await productService.deactivate(id);
      await loadProducts();
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <div>
      <h2>Products</h2>
      <ErrorMessage message={error} />

      <div className="card">
        <h3>Add product</h3>
        <form onSubmit={handleSubmit}>
          <div className="row">
            <input name="name" placeholder="Name" value={form.name} onChange={handleChange} />
            <input name="sku" placeholder="SKU (e.g. AB-1234)" value={form.sku} onChange={handleChange} />
            <input name="category" placeholder="Category" value={form.category} onChange={handleChange} />
          </div>
          <div className="row">
            <input name="description" placeholder="Description" value={form.description} onChange={handleChange} />
            <input name="price" type="number" step="0.01" placeholder="Price" value={form.price} onChange={handleChange} />
            <input name="stockQuantity" type="number" placeholder="Stock" value={form.stockQuantity} onChange={handleChange} />
          </div>
          <button type="submit">Save product</button>
        </form>
      </div>

      <div className="card">
        <label>
          <input
            type="checkbox"
            checked={includeInactive}
            onChange={(e) => setIncludeInactive(e.target.checked)}
          />{' '}
          Show inactive products
        </label>
        <table>
          <thead>
            <tr>
              <th>Id</th>
              <th>Name</th>
              <th>SKU</th>
              <th>Category</th>
              <th>Price</th>
              <th>Stock</th>
              <th>Active</th>
              <th />
            </tr>
          </thead>
          <tbody>
            {products.map((p) => (
              <tr key={p.id}>
                <td>{p.id}</td>
                <td>{p.name}</td>
                <td>{p.sku}</td>
                <td>{p.category}</td>
                <td>{p.price.toFixed(2)}</td>
                <td>{p.stockQuantity}</td>
                <td>{p.isActive ? 'Yes' : 'No'}</td>
                <td>
                  {p.isActive && (
                    <button className="secondary" onClick={() => handleDeactivate(p.id)}>Deactivate</button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

export default ProductsPage;
```

### F66 · `client/src/pages/OrdersPage.js`

```javascript
import React, { useCallback, useEffect, useState } from 'react';
import orderService from '../services/orderService';
import ErrorMessage from '../components/ErrorMessage';

const nextStatuses = {
  Pending: ['Confirmed'],
  Confirmed: ['Shipped'],
  Shipped: ['Delivered'],
  Delivered: [],
  Cancelled: []
};

function OrdersPage() {
  const [orders, setOrders] = useState([]);
  const [error, setError] = useState('');

  const loadOrders = useCallback(async () => {
    try {
      setOrders(await orderService.getAll());
    } catch (e) {
      setError(e.message);
    }
  }, []);

  useEffect(() => {
    loadOrders();
  }, [loadOrders]);

  const changeStatus = async (id, status) => {
    setError('');
    try {
      await orderService.updateStatus(id, status);
      await loadOrders();
    } catch (err) {
      setError(err.message);
    }
  };

  const cancelOrder = async (id) => {
    setError('');
    try {
      await orderService.cancel(id);
      await loadOrders();
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <div>
      <h2>Orders</h2>
      <ErrorMessage message={error} />

      <div className="card">
        <table>
          <thead>
            <tr>
              <th>Order #</th>
              <th>Customer</th>
              <th>Date</th>
              <th>Items</th>
              <th>Total</th>
              <th>Status</th>
              <th>Actions</th>
            </tr>
          </thead>
          <tbody>
            {orders.map((o) => (
              <tr key={o.id}>
                <td>{o.orderNumber}</td>
                <td>{o.customerName}</td>
                <td>{new Date(o.orderDate).toLocaleString()}</td>
                <td>{o.items.map((i) => `${i.quantity} x ${i.productName}`).join(', ')}</td>
                <td>{o.totalAmount.toFixed(2)}</td>
                <td>{o.status}</td>
                <td>
                  {nextStatuses[o.status].map((s) => (
                    <button key={s} onClick={() => changeStatus(o.id, s)}>
                      Mark {s}
                    </button>
                  ))}{' '}
                  {(o.status === 'Pending' || o.status === 'Confirmed') && (
                    <button className="danger" onClick={() => cancelOrder(o.id)}>Cancel</button>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {orders.length === 0 && <p className="muted">No orders yet.</p>}
      </div>
    </div>
  );
}

export default OrdersPage;
```

### F67 · `client/src/pages/CreateOrderPage.js`

```javascript
import React, { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import customerService from '../services/customerService';
import productService from '../services/productService';
import orderService from '../services/orderService';
import ErrorMessage from '../components/ErrorMessage';

function CreateOrderPage() {
  const navigate = useNavigate();
  const [customers, setCustomers] = useState([]);
  const [products, setProducts] = useState([]);
  const [customerId, setCustomerId] = useState('');
  const [notes, setNotes] = useState('');
  const [lines, setLines] = useState([{ productId: '', quantity: 1 }]);
  const [error, setError] = useState('');

  useEffect(() => {
    async function load() {
      try {
        const [c, p] = await Promise.all([customerService.getAll(), productService.getAll(false)]);
        setCustomers(c);
        setProducts(p);
      } catch (e) {
        setError(e.message);
      }
    }
    load();
  }, []);

  const updateLine = (index, field, value) => {
    const copy = [...lines];
    copy[index] = { ...copy[index], [field]: value };
    setLines(copy);
  };

  const addLine = () => setLines([...lines, { productId: '', quantity: 1 }]);
  const removeLine = (index) => setLines(lines.filter((_, i) => i !== index));

  const total = lines.reduce((sum, line) => {
    const product = products.find((p) => p.id === Number(line.productId));
    return product ? sum + product.price * Number(line.quantity) : sum;
  }, 0);

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    try {
      await orderService.create({
        customerId: Number(customerId),
        notes,
        items: lines
          .filter((l) => l.productId)
          .map((l) => ({ productId: Number(l.productId), quantity: Number(l.quantity) }))
      });
      navigate('/orders');
    } catch (err) {
      setError(err.message);
    }
  };

  return (
    <div>
      <h2>New order</h2>
      <ErrorMessage message={error} />

      <div className="card">
        <form onSubmit={handleSubmit}>
          <div className="row">
            <select value={customerId} onChange={(e) => setCustomerId(e.target.value)}>
              <option value="">Select customer...</option>
              {customers.map((c) => (
                <option key={c.id} value={c.id}>{c.fullName}</option>
              ))}
            </select>
            <input placeholder="Notes" value={notes} onChange={(e) => setNotes(e.target.value)} />
          </div>

          {lines.map((line, index) => (
            <div className="row" key={index}>
              <select value={line.productId} onChange={(e) => updateLine(index, 'productId', e.target.value)}>
                <option value="">Select product...</option>
                {products.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.name} ({p.price.toFixed(2)}, stock {p.stockQuantity})
                  </option>
                ))}
              </select>
              <input
                type="number"
                min="1"
                value={line.quantity}
                onChange={(e) => updateLine(index, 'quantity', e.target.value)}
              />
              {lines.length > 1 && (
                <button type="button" className="secondary" onClick={() => removeLine(index)}>Remove</button>
              )}
            </div>
          ))}

          <div className="row">
            <button type="button" className="secondary" onClick={addLine}>Add line</button>
          </div>

          <p>
            Estimated total: <strong>{total.toFixed(2)}</strong>
          </p>
          <button type="submit">Place order</button>
        </form>
      </div>
    </div>
  );
}

export default CreateOrderPage;
```

