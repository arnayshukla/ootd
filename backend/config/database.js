const mongoose = require('mongoose');

const connectDB = async () => {
    try {
        // Railway provides MONGO_URL or MONGODB_URL
        const mongoUri = process.env.MONGO_URL || process.env.MONGODB_URL;
        
        if (!mongoUri) {
            console.error('❌ MongoDB connection string not found in environment variables');
            console.error('   Expected: MONGO_URL or MONGODB_URL');
            process.exit(1);
        }

        const conn = await mongoose.connect(mongoUri, {
            // Mongoose 8.x doesn't need these options anymore, but keeping for clarity
            dbName: 'ootd', // Database name
        });

        console.log(`✅ MongoDB Connected: ${conn.connection.host}`);
        console.log(`   Database: ${conn.connection.name}`);

        // Handle connection events
        mongoose.connection.on('error', (err) => {
            console.error('MongoDB connection error:', err);
        });

        mongoose.connection.on('disconnected', () => {
            console.warn('MongoDB disconnected. Attempting to reconnect...');
        });

        mongoose.connection.on('reconnected', () => {
            console.log('MongoDB reconnected');
        });

        return conn;
    } catch (error) {
        console.error('❌ MongoDB connection failed:', error.message);
        process.exit(1);
    }
};

module.exports = connectDB;
